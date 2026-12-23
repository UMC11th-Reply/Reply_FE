"""Apply issue intake rules and update the matching Notion backlog entry."""

import json
import os
import re
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen


STATUS_LABELS = ("status:todo", "status:in-progress", "status:review")
PART_SECTION = "담당 파트"
FEATURE_SECTION = "기능 ID"
PART_LABELS = {"FE": "part:fe", "KBD": "part:kbd"}
INTAKE_COMMENT = "<!-- reply-issue-intake -->"
OWNER_SECTION = "담당자 GitHub ID"
ISSUE_KINDS = {"기능", "버그", "개발 환경"}
PR_SECTIONS = ("변경 내용", "관련 이슈", "Figma", "검증")
REQUIRED_SECTIONS = (
    PART_SECTION, "작업 유형", FEATURE_SECTION, "작업 범위 또는 재현 방법", "완료 조건", "Figma 또는 참고 링크", OWNER_SECTION
)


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
        missing.append("작업 유형에 기능, 버그, 개발 환경 중 하나를 입력")
    if len(issue.get("assignees", [])) != 1:
        missing.append("오른쪽 Assignees에서 팀원 1명 지정")
    return missing


def pr_issue_numbers(body):
    body = re.sub(r"<!--.*?-->", "", body.replace("\r\n", "\n"), flags=re.S)
    headings = re.split(r"(?m)^## (.+?)[ \t]*$", body)
    sections = {name: value.strip() for name, value in zip(headings[1::2], headings[2::2])}
    missing = [name for name in PR_SECTIONS if not sections.get(name)]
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
            f"{instructions}\n\n새 이슈는 [Reply 개발 이슈 양식]"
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
    return phase


def update_backlog(notion, database_id, issue, phase):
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

    if sys.argv[1:] == ["check-pr"]:
        pull_request = event["pull_request"]
        branch = pull_request["head"]["ref"]
        match = re.fullmatch(r"(?:feat|fix|docs|chore)/([1-9][0-9]*)-([^/]+)", branch)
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
                feature_id = issue_sections(issue)[FEATURE_SECTION]
                prefix = f"{feature_id}-"
                feature_and_name = match.group(2)
                if not feature_and_name.startswith(prefix) or feature_and_name == prefix:
                    raise ValueError(
                        f"브랜치에 이슈 #{number}의 기능 ID '{feature_id}'와 작업명을 적으세요. "
                        f"형식: 유형/{number}-{feature_id}-작업명"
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

    update_backlog(notion, os.environ["NOTION_BACKLOG_DATABASE_ID"], issue, phase)


if __name__ == "__main__":
    main()
