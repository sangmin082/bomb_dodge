#!/usr/bin/env python3
"""TestFlight 내부 테스터 그룹을 만들고, 계정 소유자·관리자를 테스터로 넣는다.

내부 그룹은 모든 빌드를 자동으로 받으므로 한 번만 실행하면 된다.
저장소가 공개라 실행 기록도 공개된다 — 이름과 메일 주소는 출력하지 않는다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"
GROUP_NAME = "내부 테스터"
ROLES = {"ACCOUNT_HOLDER", "ADMIN"}


def token():
    with open(os.environ["ASC_KEY_PATH"]) as f:
        key = f.read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


def call(method, path, params=None, body=None):
    """(상태 코드, 응답)을 돌려준다. 오류 본문에는 메일 주소가 섞일 수 있어 코드만 남긴다."""
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            raw = res.read()
            return res.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        try:
            codes = [err.get("code", "?") for err in json.load(e).get("errors", [])]
        except Exception:
            codes = []
        return e.code, {"codes": codes}


def must(method, path, params=None, body=None):
    status, data = call(method, path, params, body)
    if status >= 300:
        sys.exit(f"::error::App Store Connect API {method} {path} 실패 ({status}) {data.get('codes')}")
    return data


def summary(text):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text + "\n")
    print(text)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    args = parser.parse_args()

    apps = must("GET", "/v1/apps", {"filter[bundleId]": args.bundle_id})["data"]
    app = next((a for a in apps if a["attributes"]["bundleId"] == args.bundle_id), None)
    if app is None:
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다.")

    groups = must("GET", f"/v1/apps/{app['id']}/betaGroups", {"limit": 200})["data"]
    group = next((g for g in groups if g["attributes"].get("isInternalGroup")), None)
    if group is None:
        group = must("POST", "/v1/betaGroups", body={"data": {
            "type": "betaGroups",
            "attributes": {"name": GROUP_NAME, "isInternalGroup": True, "hasAccessToAllBuilds": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}}},
        }})["data"]
        print("내부 테스터 그룹을 만들었습니다.")
    else:
        print("내부 테스터 그룹이 이미 있습니다.")

    users = must("GET", "/v1/users", {"limit": 200})["data"]
    people = [u["attributes"] for u in users if ROLES & set(u["attributes"].get("roles") or [])]
    if not people:
        sys.exit("::error::계정 소유자·관리자를 찾지 못했습니다.")

    added = 0
    for person in people:
        email = person.get("username")
        if not email:
            continue
        status, data = call("POST", "/v1/betaTesters", body={"data": {
            "type": "betaTesters",
            "attributes": {"email": email, "firstName": person.get("firstName"), "lastName": person.get("lastName")},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}},
        }})
        if status < 300:
            added += 1
            continue
        # 이미 다른 앱의 테스터면 새로 만들 수 없다 — 찾아서 이 그룹에 넣는다.
        found = must("GET", "/v1/betaTesters", {"filter[email]": email, "limit": 1})["data"]
        if not found:
            sys.exit(f"::error::테스터를 만들지 못했습니다 ({status}) {data.get('codes')}")
        status, data = call("POST", f"/v1/betaGroups/{group['id']}/relationships/betaTesters",
                            body={"data": [{"type": "betaTesters", "id": found[0]["id"]}]})
        if status >= 300:
            sys.exit(f"::error::테스터를 그룹에 넣지 못했습니다 ({status}) {data.get('codes')}")
        added += 1

    summary(f"## TestFlight 내부 테스터 {added}명 (계정 소유자·관리자)\n\n"
            "TestFlight 앱을 같은 Apple 계정으로 열면 앱이 나타납니다. 새 빌드도 자동으로 받습니다.")


if __name__ == "__main__":
    main()
