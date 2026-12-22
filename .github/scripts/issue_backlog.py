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
NEEDS_INFO = "needs-info"
REQUIRED_SECTIONS = (
    "작업 유형", "기능 ID", "작업 범위 또는 재현 방법", "완료 조건", "Figma 또는 참고 링크"
)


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
        raise RuntimeError(f"{method} {base}{path}: HTTP {error.code}") from None


def missing_requirements(issue):
    body = issue.get("body") or ""
    headings = re.split(r"(?m)^### (.+?)\s*$", body)
    sections = dict(zip(headings[1::2], headings[2::2]))
    missing = [
        name for name in REQUIRED_SECTIONS
        if sections.get(name, "").strip() in {"", "_No response_"}
    ]
    if len(issue.get("assignees", [])) != 1:
        missing.append("담당자 1명")
    return missing


def update_github_labels(github, path, issue, event):
    current = {label["name"] for label in issue["labels"]}
    missing = missing_requirements(issue)
    event_label = event.get("label", {}).get("name")
    phases = current.intersection(STATUS_LABELS)
    # When switching states, the newly added label takes priority.
    phase = (
        event_label if event.get("action") == "labeled" and event_label in phases
        else next((label for label in reversed(STATUS_LABELS) if label in phases), STATUS_LABELS[0])
    )
    desired = {phase}
    if missing:
        desired.add(NEEDS_INFO)
    managed = current.intersection((*STATUS_LABELS, NEEDS_INFO))
    if desired - current:
        github("POST", f"{path}/labels", {"labels": sorted(desired - current)})
    for name in sorted(managed - desired):
        github("DELETE", f"{path}/labels/{quote(name, safe='')}")
    return phase, missing


def update_backlog(notion, database_id, issue, phase, missing):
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

    if not pages and missing:
        print("Backlog entry is pending the required issue information.")
        return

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
        body = event["pull_request"].get("body") or ""
        numbers = set(re.findall(r"(?im)^\s*(?:Closes|Refs)\s+#([1-9]\d*)\b", body))
        if not numbers:
            raise ValueError("PR 본문에 Closes #이슈번호 또는 Refs #이슈번호를 한 줄에 적으세요.")
        for number in sorted(numbers):
            issue = github("GET", f"/repos/{repository}/issues/{number}")
            if "pull_request" in issue:
                raise ValueError(f"#{number}는 작업 이슈가 아닌 PR입니다.")
            missing = missing_requirements(issue)
            if missing:
                raise ValueError(f"이슈 #{number} 필수 항목 누락: {', '.join(missing)}")
        return

    issue_number = int(os.environ["ISSUE_NUMBER"])
    if issue_number < 1:
        raise ValueError("Issue number must be positive.")

    path = f"/repos/{repository}/issues/{issue_number}"
    issue = github("GET", path)
    if "pull_request" in issue:
        raise ValueError("Select a GitHub issue number, not a pull request number.")
    phase, missing = update_github_labels(github, path, issue, event)
    if missing:
        print(f"::warning::필수 항목 누락: {', '.join(missing)}")

    token = os.environ.get("NOTION_TOKEN")
    if not token:
        print("Notion backlog sync awaits the NOTION_TOKEN repository secret.")
        return
    notion_headers = {"Authorization": f"Bearer {token}", "Notion-Version": "2025-09-03"}

    def notion(method, path, payload=None):
        return request("https://api.notion.com/v1", notion_headers, method, path, payload)

    update_backlog(notion, os.environ["NOTION_BACKLOG_DATABASE_ID"], issue, phase, missing)


if __name__ == "__main__":
    main()
