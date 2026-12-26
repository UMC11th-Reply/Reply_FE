"""Apply issue intake rules and update the matching Notion backlog entry."""

import json
import os
import re
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen


STATUS_LABELS = ("status:todo", "status:in-progress", "status:review")
PART_SECTION = "담당 파트"
FEATURE_SECTION = "기능 ID"
FEATURE_ID_PATTERN = re.compile(r"[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*|공통")
PART_LABELS = {"FE": "part:fe", "KBD": "part:kbd"}
DOMAIN_SECTION = "작업 도메인"
DOMAIN_LABELS = ("home", "my", "onboarding", "keyboard", "core", "ios", "infra")
INTAKE_COMMENT = "<!-- reply-issue-intake -->"
OWNER_SECTION = "담당자 GitHub ID"
# "개발 환경" is what issues made with the old single form contain.
ISSUE_KINDS = {"기능", "버그", "리팩터링", "작업", "문서", "개발 환경"}
PR_TITLE = re.compile(r"\[(?:Feature|Bug|Refactor|Task|Document)\] \S")
PR_SECTIONS = ("변경 내용", "관련 이슈", "Figma", "검증")
REQUIRED_SECTIONS = (PART_SECTION, "작업 유형", OWNER_SECTION)  # the forms require the rest


class ApiError(RuntimeError):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


def request(base, headers, method, path, payload=None):
    data = json.dumps(payload, ensure_ascii=False).encode() if payload is not None else None
    req = Request(
        f"{base}{path}", data=data, method=method,
        headers={**headers, "Content-Type": "application/json"},
    )
    try:
        with urlopen(req, timeout=15) as response:
            body = response.read()
            return json.loads(body) if body else None
    except HTTPError as error:
        if method == "DELETE" and error.code == 404:
            return None  # The label could have been removed since we read the issue.
        raise ApiError(error.code, f"{method} {base}{path}: HTTP {error.code}") from None


def issue_sections(issue):
    body = issue.get("body") or ""
    headings = re.split(r"(?m)^### (.+?)[ \t]*$", body)
    return {name.strip(): value.strip() for name, value in zip(headings[1::2], headings[2::2])}


def requested_owner(issue):
    owner = issue_sections(issue).get(OWNER_SECTION, "").removeprefix("@")
    return owner if re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?", owner) else None


def issue_part(issue):
    part = issue_sections(issue).get(PART_SECTION)
    return part if part in PART_LABELS else None


def issue_domains(issue):
    # A multi-select dropdown in the issue form renders as "home, my".
    picked = issue_sections(issue).get(DOMAIN_SECTION, "").split(",")
    return {name.strip() for name in picked} & set(DOMAIN_LABELS)


def pr_domains(body):
    section = re.search(rf"(?ms)^## {DOMAIN_SECTION}[ \t]*$(.*?)(?=^## |\Z)", body.replace("\r\n", "\n"))
    checked = re.findall(r"(?m)^[ \t]*- \[[xX]\] `([a-z]+)`", section[1] if section else "")
    return set(checked) & set(DOMAIN_LABELS)


def replace_domain_labels(github, path, current, domains):
    """Nothing picked leaves labels added by hand alone."""
    if not domains:
        return
    if domains - current:
        github("POST", f"{path}/labels", {"labels": sorted(domains - current)})
    for name in sorted(current.intersection(DOMAIN_LABELS) - domains):
        github("DELETE", f"{path}/labels/{quote(name, safe='')}")


def missing_requirements(issue):
    sections = issue_sections(issue)
    missing = [
        name for name in REQUIRED_SECTIONS
        if sections.get(name, "") in {"", "_No response_"}
    ]
    if OWNER_SECTION not in missing and not requested_owner(issue):
        missing.append("담당자 GitHub ID에 사용자명 한 개 입력")
    if PART_SECTION not in missing and not issue_part(issue):
        missing.append("담당 파트에 FE 또는 KBD 입력")
    if "작업 유형" not in missing and sections.get("작업 유형") not in ISSUE_KINDS:
        missing.append("작업 유형에 기능, 버그, 리팩터링, 작업, 문서 중 하나를 입력")
    if len(issue.get("assignees", [])) != 1:
        missing.append("오른쪽 Assignees에서 팀원 1명 지정")
    return missing


def pr_issue_numbers(body):
    body = re.sub(r"<!--.*?-->", "", body.replace("\r\n", "\n"), flags=re.S)
    headings = re.split(r"(?m)^## (.+?)[ \t]*$", body)
    sections = {name: value.strip() for name, value in zip(headings[1::2], headings[2::2])}
    # An untouched template bullet or unchecked box does not count as content.
    blank = r"(?m)^[ \t]*-(?:[ \t]+\[ \].*|[ \t]+`파일 경로`: 변경 내용)?[ \t]*$"
    missing = [name for name in PR_SECTIONS if not re.sub(blank, "", sections.get(name, "")).strip()]
    if missing:
        raise ValueError(f"PR 템플릿 필수 항목 누락: {', '.join(missing)}")
    numbers = set(re.findall(r"(?im)^[ \t]*(?:Closes|Refs)[ \t]+#([1-9]\d*)[ \t]*$", sections["관련 이슈"]))
    if not numbers:
        raise ValueError("관련 이슈에 Closes #이슈번호 또는 Refs #이슈번호를 한 줄로 적으세요.")
    return numbers


def assign_requested_owner(github, path, issue):
    owner = requested_owner(issue)
    if not owner or issue.get("assignees"):
        return issue
    try:
        return github("POST", f"{path}/assignees", {"assignees": [owner]})
    except ApiError as error:
        if error.status not in {403, 404, 422}:
            raise
        return issue  # Leave the issue open and explain how to choose an eligible assignee.


def update_intake_guide(github, path, repository, missing):
    if missing:
        instructions = "\n".join(f"- {item}" for item in missing)
        body = (
            f"{INTAKE_COMMENT}\n이슈를 검토할 수 있도록 아래 항목을 보완해 주세요.\n\n"
            f"{instructions}\n\n새 이슈는 [이슈 양식]"
            f"(https://github.com/{repository}/issues/new/choose)에서 등록할 수 있습니다."
        )
    else:
        body = f"{INTAKE_COMMENT}\n필수 정보와 담당자 1명을 확인했습니다."

    page = 1
    while True:
        comments = github("GET", f"{path}/comments?per_page=100&page={page}")
        for comment in comments:
            if comment["user"]["login"] == "github-actions[bot]" and comment["body"].startswith(INTAKE_COMMENT):
                if comment["body"] != body:
                    github("PATCH", f"/repos/{repository}/issues/comments/{comment['id']}", {"body": body})
                return
        if len(comments) < 100:
            break
        page += 1
    if missing:
        github("POST", f"{path}/comments", {"body": body})


def update_github_labels(github, path, issue, event):
    current = {label["name"] for label in issue["labels"]}
    event_label = event.get("label", {}).get("name")
    phases = current.intersection(STATUS_LABELS)
    # When switching states, the newly added label takes priority.
    phase = (
        event_label if event.get("action") == "labeled" and event_label in phases
        else next((label for label in reversed(STATUS_LABELS) if label in phases), STATUS_LABELS[0])
    )
    desired = {phase}
    obsolete = phases - desired
    part = issue_part(issue)
    if part:
        desired.add(PART_LABELS[part])
        obsolete.update(current.intersection(PART_LABELS.values()) - desired)
    if desired - current:
        github("POST", f"{path}/labels", {"labels": sorted(desired - current)})
    for name in sorted(obsolete):
        github("DELETE", f"{path}/labels/{quote(name, safe='')}")
    replace_domain_labels(github, path, current, issue_domains(issue))
    return phase


def kst_date(timestamp):
    utc = datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
    return utc.astimezone(timezone(timedelta(hours=9))).date().isoformat()


def find_page(notion, source_id, prop, condition):
    pages = notion("POST", f"/data_sources/{source_id}/query", {
        "filter": {"property": prop, "title": condition}, "page_size": 2,
    })["results"]
    return pages[0]["id"] if len(pages) == 1 else None


def link_properties(notion, source_id, milestone_source_id, sections):
    """Relations picked in the issue form. A miss is reported, not fatal."""
    links = {}
    stage = sections.get("개발 단계", "")
    if milestone_source_id and stage not in {"", "_No response_"}:
        try:
            if page := find_page(notion, milestone_source_id, "이름", {"equals": stage}):
                links["관련 마일스톤"] = {"relation": [{"id": page}]}
            else:
                print(f"No single milestone named {stage}.")
        except ApiError as error:
            print(f"Milestone link skipped (is the connection added to that database?): {error}")
    if match := re.fullmatch(r"(?:(BE|FE)[ \t]*)?#?([1-9]\d*)", sections.get("원본 이슈", ""), re.I):
        key = f"[Reply_{(match[1] or 'FE').upper()}#{match[2]}] "
        if page := find_page(notion, source_id, "title", {"starts_with": key}):
            links["원본 이슈"] = {"relation": [{"id": page}]}
        else:
            print(f"Original issue {key.strip()} is not on the board.")
    return links


def update_backlog(notion, database_id, issue, phase, milestone_source_id=None):
    database = notion("GET", f"/databases/{database_id}")
    sources = database["data_sources"]
    if len(sources) != 1:
        raise RuntimeError("The backlog must have exactly one data source.")
    source_id = sources[0]["id"]
    key = f"[Reply_FE#{issue['number']}] "
    pages = notion("POST", f"/data_sources/{source_id}/query", {
        "filter": {"property": "title", "title": {"starts_with": key}},
        "page_size": 2,
    })["results"]
    if len(pages) > 1:
        raise RuntimeError(f"Multiple backlog entries match {key.strip()}.")

    if issue["state"] == "closed":
        status = "완료"
    elif phase == STATUS_LABELS[0]:
        status = "시작 전"
    else:
        status = "진행 중"

    properties = {
        "title": {"title": [{"type": "text", "text": {
            "content": f"{key}{issue['title']}", "link": {"url": issue["html_url"]},
        }}]},
        "상태": {"status": {"name": status}},
    }
    if part := issue_part(issue):
        properties["담당파트"] = {"select": {"name": part}}
    assignees = ", ".join(user["login"] for user in issue.get("assignees", []))
    for name, value in (("작성자(GitHub)", issue["user"]["login"]), ("담당자(GitHub)", assignees)):
        properties[name] = {"rich_text": [{"type": "text", "text": {"content": value}}] if value else []}
    if (kind := issue_sections(issue).get("작업 유형")) in ISSUE_KINDS:
        properties["유형"] = {"select": {"name": kind}}
    if created := issue.get("created_at"):
        closed = issue.get("closed_at") if issue["state"] == "closed" else None
        properties["작업 일정"] = {"date": {"start": kst_date(created), "end": kst_date(closed) if closed else None}}
    properties.update(link_properties(notion, source_id, milestone_source_id, issue_sections(issue)))
    if pages:
        notion("PATCH", f"/pages/{pages[0]['id']}", {"properties": properties})
    else:
        notion("POST", "/pages", {
            "parent": {"type": "data_source_id", "data_source_id": source_id},
            "properties": properties,
        })
    print(f"Backlog issue #{issue['number']} → {status}")


def main():
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
    repository = os.environ["GITHUB_REPOSITORY"]
    gh_headers = {"Authorization": f"Bearer {os.environ['GH_TOKEN']}", "Accept": "application/vnd.github+json"}

    def github(method, path, payload=None):
        return request("https://api.github.com", gh_headers, method, path, payload)

    if sys.argv[1:] == ["label-pr"]:
        pull_request = event["pull_request"]
        current = {label["name"] for label in pull_request["labels"]}
        path = f"/repos/{repository}/issues/{pull_request['number']}"
        replace_domain_labels(github, path, current, pr_domains(pull_request.get("body") or ""))
        return

    if sys.argv[1:] == ["check-pr"]:
        pull_request = event["pull_request"]
        if not PR_TITLE.match(pull_request.get("title") or ""):
            raise ValueError("PR 제목은 [Feature], [Bug], [Refactor], [Task], [Document] 중 하나로 시작하세요. 예: [Feature] 말투 선택 추가")
        branch = pull_request["head"]["ref"]
        match = re.fullmatch(r"(?:feat|fix|docs|chore|refactor)/([1-9][0-9]*)-([^/,\s]+)", branch)
        if not match:
            raise ValueError("작업 브랜치는 유형/이슈번호-기능ID-작업명 형식을 사용하세요. 예: fix/12-C104-reply-insert")

        numbers = pr_issue_numbers(pull_request.get("body") or "")
        branch_issue = match.group(1)
        if branch_issue not in numbers:
            raise ValueError(
                f"브랜치의 이슈 #{branch_issue}를 PR 관련 이슈에 "
                f"Closes #{branch_issue} 또는 Refs #{branch_issue}로 적으세요."
            )

        for number in sorted(numbers):
            issue = github("GET", f"/repos/{repository}/issues/{number}")
            if "pull_request" in issue:
                raise ValueError(f"#{number}는 작업 이슈가 아닌 PR입니다.")
            missing = missing_requirements(issue)
            if missing:
                raise ValueError(f"이슈 #{number} 필수 항목 누락: {', '.join(missing)}")
            if number == branch_issue:
                sections = issue_sections(issue)
                feature_id = sections.get(FEATURE_SECTION, "")
                if feature_id in {"", "_No response_"}:
                    if sections["작업 유형"] in {"기능", "버그"}:
                        raise ValueError(f"이슈 #{number}의 기능 ID를 입력하세요. 공통 기능이라면 공통을 입력하세요.")
                    feature_id = "공통"
                feature_ids = [value.strip() for value in feature_id.split(",")]
                if not all(FEATURE_ID_PATTERN.fullmatch(value) for value in feature_ids):
                    raise ValueError(
                        f"이슈 #{number}의 기능 ID를 수정해 주세요. "
                        "대표 ID 한 개를 공백 없이 입력하세요. 예시는 NAV-1 또는 KBD-03입니다."
                    )
                feature_and_name = match.group(2)
                # F101과 F101-0이 모두 있으면 더 긴 ID를 먼저 해석한다.
                branch_feature = max(
                    (
                        value for value in feature_ids
                        if feature_and_name == value or feature_and_name.startswith(f"{value}-")
                    ),
                    key=len,
                    default=None,
                )
                if branch_feature is None or feature_and_name in {branch_feature, f"{branch_feature}-"}:
                    raise ValueError(
                        f"이슈 #{number}의 기능 ID 중 하나({', '.join(feature_ids)})를 "
                        "작업 브랜치에 사용하세요. "
                        f"형식 예시는 유형/{number}-{feature_ids[0]}-작업명입니다."
                    )
        return

    issue_number = int(os.environ["ISSUE_NUMBER"])
    if issue_number < 1:
        raise ValueError("Issue number must be positive.")

    path = f"/repos/{repository}/issues/{issue_number}"
    issue = github("GET", path)
    if "pull_request" in issue:
        raise ValueError("Select a GitHub issue number, not a pull request number.")
    phase = update_github_labels(github, path, issue, event)
    action = event.get("action")
    if issue["state"] == "open" and action not in {"labeled", "unlabeled"}:
        if action in {"opened", "edited", None}:
            issue = assign_requested_owner(github, path, issue)
        update_intake_guide(github, path, repository, missing_requirements(issue))

    token = os.environ.get("NOTION_TOKEN")
    if not token:
        print("Notion backlog sync awaits the NOTION_TOKEN repository secret.")
        return
    notion_headers = {"Authorization": f"Bearer {token}", "Notion-Version": "2025-09-03"}

    def notion(method, path, payload=None):
        return request("https://api.notion.com/v1", notion_headers, method, path, payload)

    update_backlog(
        notion, os.environ["NOTION_BACKLOG_DATABASE_ID"], issue, phase,
        os.environ.get("NOTION_MILESTONE_SOURCE_ID"),
    )


if __name__ == "__main__":
    main()
