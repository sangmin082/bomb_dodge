#!/usr/bin/env python3
"""App Store Connect API로 폭탄 피하기의 출시 준비를 한다.

--mode inspect      지금 상태만 보여 준다 (아무것도 바꾸지 않음)
--mode apply        아래를 만들거나 고친다. 여러 번 돌려도 결과는 같다.
  1. 앱 버전: 없으면 만들고, 설명·키워드·프로모션 텍스트·URL(docs/APP_STORE.md), 저작권, 빌드 연결
  2. 앱 정보: 부제, 개인정보 처리방침 URL, 카테고리, 콘텐츠 권한, 연령 등급
  3. 가격(무료)과 판매 국가(전체) — 정해져 있지 않을 때만
  4. 앱 심사 정보: 메모. 연락처와 저작권은 같은 계정의 다른 앱에서 복사한다
  5. 영어(en-US) 현지화: 이름·부제·설명·키워드
--mode screenshots  --shots-dir 아래 ko, en 폴더의 png로 스크린샷을 바꾼다
--mode submit       심사에 제출한다

사람이 해야 하는 일은 하지 않는다: 앱 개인정보 보호(API가 없음).
연락처 같은 개인정보는 로그에 찍지 않는다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

EN_NAME_FALLBACKS = ["Bomb Dodge: Puzzle Path", "Bomb Dodge - Beat the Blast", "Bomb Dodge Hard Hat"]
SCREENSHOT_TYPE = "APP_IPHONE_67"
URLS = {
    "supportUrl": "https://sangmin082.github.io/bomb_dodge/",
    "marketingUrl": "https://sangmin082.github.io/bomb_dodge/",
    "privacyPolicyUrl": "https://sangmin082.github.io/bomb_dodge/privacy.html",
}
CATEGORIES = {"primaryCategory": "GAMES", "primarySubcategoryOne": "GAMES_ACTION", "primarySubcategoryTwo": "GAMES_PUZZLE"}
# 연령 등급 설문: 만화 폭력만 약하게, 광고 있음, 나머지는 없음
AGE_RATING = {"violenceCartoonOrFantasy": "INFREQUENT_OR_MILD", "advertising": True}
AGE_RATING_BOOLEANS = {"gambling", "unrestrictedWebAccess", "lootBox", "advertising", "ageAssurance",
                       "healthOrWellnessTopics", "messagingAndChat", "parentalControls", "userGeneratedContent",
                       "socialNetworking", "seventeenPlus", "datingAndRelationships", "sharedLocation",
                       "socialMedia", "socialMediaAgeRestricted"}
AGE_RATING_SKIP = {"kidsAgeBand", "koreaAgeRatingOverride", "ageRatingOverride", "ageRatingOverrideV2",
                   "developerAgeRatingInfoUrl", "gracRatingClassificationNumber"}

EDITABLE_VERSION_STATES = {
    "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY",
}


class ApiError(Exception):
    pass


# MARK: - API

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
    url = path if path.startswith("http") else API + path
    if params:
        url += ("&" if "?" in url else "?") + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            raw = res.read()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        try:
            errors = json.loads(detail).get("errors", [])
            parts = []
            for err in errors:
                text = f"{err.get('code')}: {err.get('detail') or err.get('title')}"
                if err.get("source"):
                    text += f" {err['source']}"
                parts.append(text)
            detail = " | ".join(parts) or detail
        except ValueError:
            pass
        short = path.replace(API, "")
        raise ApiError(f"{method} {short} → {e.code}: {detail}") from None


def get_or_none(path, params=None):
    try:
        return call("GET", path, params)
    except ApiError as e:
        if "→ 404" in str(e):
            return None
        raise


def get_all(path, params=None):
    out = []
    res = call("GET", path, params)
    while True:
        out += res.get("data", [])
        nxt = (res.get("links") or {}).get("next")
        if not nxt:
            return out
        res = call("GET", nxt)


def related(res):
    """GET .../relationship 응답의 data (없으면 None)"""
    if not res:
        return None
    return res.get("data") or None


# MARK: - 문서에서 문구 읽기

def store_texts():
    text = open(os.path.join(ROOT, "docs", "APP_STORE.md"), encoding="utf-8").read()

    def section(title):
        at = text.index("\n## " + title + "\n")
        end = text.find("\n## ", at + 1)
        return text[at:end if end != -1 else len(text)]

    def block(part, marker):
        at = part.index(marker)
        return re.search(r"```\n(.*?)\n```", part[at:], re.S).group(1).strip()

    def table_value(part, label):
        return re.search(r"^\| " + re.escape(label) + r" \| (.+?) \|$", part, re.M).group(1).strip()

    texts = {}
    for lang, title in [("ko", "한국어"), ("en", "영어")]:
        part = section(title)
        texts[lang] = {
            "subtitle": table_value(part, "부제"),
            "promotionalText": block(part, "프로모션 텍스트:"),
            "description": block(part, "설명:"),
            "keywords": block(part, "키워드:"),
            "whatsNew": block(part, "새로운 기능:"),
        }
    texts["en"]["name"] = table_value(section("영어"), "이름")
    texts["reviewNotes"] = block(section("앱 심사 메모"), "```")
    limits = {"subtitle": 30, "promotionalText": 170, "description": 4000, "keywords": 100, "whatsNew": 4000}
    for lang in ("ko", "en"):
        for key, limit in limits.items():
            if len(texts[lang][key]) > limit:
                raise SystemExit(f"{lang}.{key}가 {limit}자를 넘습니다 ({len(texts[lang][key])}자)")
    if len(texts["reviewNotes"]) > 4000:
        raise SystemExit("심사 메모가 4000자를 넘습니다")
    return texts


# MARK: - 결과 기록

RESULTS = []


def step(name, func, *args):
    try:
        detail = func(*args)
        RESULTS.append(("✅", name, detail or ""))
        print(f"✅ {name}: {detail or ''}")
        return detail
    except ApiError as e:
        RESULTS.append(("❌", name, str(e)))
        print(f"❌ {name}: {e}")
        return None


def summary(lines):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write("\n".join(lines) + "\n")


# MARK: - 조회

def find_app(bundle_id):
    apps = call("GET", "/v1/apps", {"filter[bundleId]": bundle_id})["data"]
    app = next((a for a in apps if a["attributes"]["bundleId"] == bundle_id), None)
    if not app:
        raise SystemExit(f"App Store Connect에 {bundle_id} 앱이 없습니다")
    return app


def versions_of(app_id):
    return get_all(f"/v1/apps/{app_id}/appStoreVersions", {"filter[platform]": "IOS", "limit": 50})


def version_state(version):
    attrs = version["attributes"]
    return attrs.get("appVersionState") or attrs.get("appStoreState")


def builds_for(app_id, version_string):
    res = call("GET", "/v1/builds", {
        "filter[app]": app_id,
        "filter[preReleaseVersion.version]": version_string,
        "sort": "-uploadedDate",
        "limit": 20,
    })
    return res.get("data", [])


def inspect(app, version_string):
    app_id = app["id"]
    print(f"\n== 앱: {app['attributes'].get('name')} ({app_id})")

    print("\n== 버전")
    for v in versions_of(app_id):
        a = v["attributes"]
        print(f"  {a['versionString']:8} {version_state(v):28} release={a.get('releaseType')} created={a.get('createdDate')}")

    print(f"\n== 빌드 ({version_string})")
    for b in builds_for(app_id, version_string)[:8]:
        a = b["attributes"]
        print(f"  build {a['version']:5} {a['processingState']:12} expired={a.get('expired')} uploaded={a.get('uploadedDate')}")

    aa = app["attributes"]
    print(f"\n== 앱 설정: contentRights={aa.get('contentRightsDeclaration')} primaryLocale={aa.get('primaryLocale')}")
    print(f"  가격: {describe_app_price(app_id)}")
    print(f"  판매 국가: {describe_app_availability(app_id)}")

    v = next((v for v in versions_of(app_id) if v["attributes"]["versionString"] == version_string), None)
    if v:
        print(f"\n== 버전 {version_string} 메타데이터")
        for loc in get_all(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations"):
            la = loc["attributes"]
            print(f"  · {la.get('locale')}: whatsNew={short(la.get('whatsNew'))} description={len(la.get('description') or '')}자 "
                  f"keywords={len(la.get('keywords') or '')}자 promo={len(la.get('promotionalText') or '')}자 "
                  f"support={'있음' if la.get('supportUrl') else '없음'}")
            for shot_set in get_all(f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets"):
                count = len(get_all(f"/v1/appScreenshotSets/{shot_set['id']}/appScreenshots"))
                print(f"     스크린샷 {shot_set['attributes'].get('screenshotDisplayType')}: {count}장")
        print(f"  저작권: {'있음' if v['attributes'].get('copyright') else '없음'}")
        build = related(get_or_none(f"/v1/appStoreVersions/{v['id']}/build"))
        print(f"  연결된 빌드: {build['attributes']['version'] if build else '없음'}")
        detail = related(get_or_none(f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail"))
        if detail:
            da = detail["attributes"]
            contact = all(da.get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail"))
            print(f"  심사 정보: 연락처 {'있음' if contact else '빠짐'}, 메모 {len(da.get('notes') or '')}자, "
                  f"데모 계정 필요={da.get('demoAccountRequired')}")
        else:
            print("  심사 정보: 없음")

    print("\n== 앱 정보 / 연령 등급")
    for info in get_all(f"/v1/apps/{app_id}/appInfos"):
        ia = info["attributes"]
        state = ia.get("state") or ia.get("appStoreState")
        print(f"  appInfo {info['id']} state={state}")
        locs = get_all(f"/v1/appInfos/{info['id']}/appInfoLocalizations")
        print("   현지화: " + ", ".join(
            f"{l['attributes']['locale']}({l['attributes'].get('name')} / {l['attributes'].get('subtitle')} / "
            f"privacy={'있음' if l['attributes'].get('privacyPolicyUrl') else '없음'})" for l in locs))
        for rel in CATEGORIES:
            cat = related(get_or_none(f"/v1/appInfos/{info['id']}/{rel}"))
            print(f"   {rel}: {cat['id'] if cat else '없음'}")
        decl = related(get_or_none(f"/v1/appInfos/{info['id']}/ageRatingDeclaration"))
        if decl:
            print("   연령 등급: " + json.dumps(decl["attributes"], ensure_ascii=False))


def short(text, n=40):
    if not text:
        return "없음"
    text = text.replace("\n", " ")
    return text[:n] + ("…" if len(text) > n else "")


def describe_app_price(app_id):
    res = get_or_none(f"/v1/appPriceSchedules/{app_id}/manualPrices", {"include": "appPricePoint,territory", "limit": 50})
    if not res or not res.get("data"):
        return "없음"
    points = {i["id"]: i for i in res.get("included", []) if i["type"] == "appPricePoints"}
    out = []
    for price in res["data"]:
        rel = price.get("relationships") or {}
        pp = points.get(((rel.get("appPricePoint") or {}).get("data") or {}).get("id"))
        terr = ((rel.get("territory") or {}).get("data") or {}).get("id")
        out.append(f"{terr} {pp['attributes'].get('customerPrice') if pp else '?'}")
    return ", ".join(out)


def describe_app_availability(app_id):
    avail = related(get_or_none(f"/v1/apps/{app_id}/appAvailabilityV2"))
    if not avail:
        return "없음"
    terr = get_all(f"/v2/appAvailabilities/{avail['id']}/territoryAvailabilities", {"limit": 200})
    on = [t for t in terr if t["attributes"].get("available")]
    return f"{len(on)}개 국가, 새 국가 자동 추가={avail['attributes'].get('availableInNewTerritories')}"


# MARK: - 가격과 판매 국가

def ensure_app_price(app_id):
    current = describe_app_price(app_id)
    if current != "없음":
        return f"이미 있음 ({current})"
    points = get_all(f"/v1/apps/{app_id}/appPricePoints", {"filter[territory]": "KOR", "limit": 200})
    point = next((p for p in points if float(p["attributes"]["customerPrice"]) == 0), None)
    if not point:
        raise ApiError("무료 가격대를 찾지 못했습니다")
    call("POST", "/v1/appPriceSchedules", body={
        "data": {
            "type": "appPriceSchedules",
            "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "baseTerritory": {"data": {"type": "territories", "id": "KOR"}},
                "manualPrices": {"data": [{"type": "appPrices", "id": "${price}"}]},
            },
        },
        "included": [{
            "type": "appPrices",
            "id": "${price}",
            "attributes": {"startDate": None},
            "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": point["id"]}}},
        }],
    })
    return "무료"


def ensure_app_availability(app_id):
    current = describe_app_availability(app_id)
    if current != "없음" and not current.startswith("0개"):
        return f"이미 있음 ({current})"
    territories = get_all("/v1/territories", {"limit": 200})
    call("POST", "/v2/appAvailabilities", body={
        "data": {
            "type": "appAvailabilities",
            "attributes": {"availableInNewTerritories": True},
            "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "territoryAvailabilities": {"data": [
                    {"type": "territoryAvailabilities", "id": "${" + t["id"] + "}"} for t in territories]},
            },
        },
        "included": [{
            "type": "territoryAvailabilities",
            "id": "${" + t["id"] + "}",
            "attributes": {"available": True},
            "relationships": {"territory": {"data": {"type": "territories", "id": t["id"]}}},
        } for t in territories],
    })
    return f"전체 {len(territories)}개 국가"


def submit_version(app_id, version_string):
    """버전을 심사에 제출한다. 붙은 빌드가 가장 최신의 처리 완료 빌드일 때만."""
    version = next((v for v in versions_of(app_id) if v["attributes"]["versionString"] == version_string), None)
    if not version:
        raise ApiError(f"{version_string} 버전이 없습니다")
    state = version_state(version)
    if state != "PREPARE_FOR_SUBMISSION":
        return f"제출할 상태가 아님 ({state})"
    current = related(get_or_none(f"/v1/appStoreVersions/{version['id']}/build"))
    if not current:
        raise ApiError("연결된 빌드가 없습니다")
    builds = [b for b in builds_for(app_id, version_string)
              if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")]
    newest = max(builds, key=lambda b: int(b["attributes"]["version"]) if b["attributes"]["version"].isdigit() else 0)
    if current["id"] != newest["id"]:
        raise ApiError(f"연결된 빌드가 최신({newest['attributes']['version']})이 아닙니다. apply를 먼저 돌리세요")

    # 열려 있는 제출 묶음이 있으면 다시 쓰고, 없으면 만든다
    open_subs = call("GET", "/v1/reviewSubmissions", {
        "filter[app]": app_id, "filter[platform]": "IOS", "filter[state]": "READY_FOR_REVIEW",
    }).get("data", [])
    if open_subs:
        sub_id = open_subs[0]["id"]
    else:
        sub_id = call("POST", "/v1/reviewSubmissions", body={"data": {
            "type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
        }})["data"]["id"]
    items = call("GET", f"/v1/reviewSubmissions/{sub_id}/items", {"include": "appStoreVersion"}).get("data", [])
    has_version = any(((i.get("relationships") or {}).get("appStoreVersion") or {}).get("data", {}) and
                      i["relationships"]["appStoreVersion"]["data"]["id"] == version["id"] for i in items)
    if not has_version:
        call("POST", "/v1/reviewSubmissionItems", body={"data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}},
            },
        }})
    res = call("PATCH", f"/v1/reviewSubmissions/{sub_id}", body={"data": {
        "type": "reviewSubmissions", "id": sub_id, "attributes": {"submitted": True},
    }})
    return f"{version_string} (빌드 {newest['attributes']['version']}) 제출함 → {res['data']['attributes'].get('state')}"


# MARK: - 앱 버전

def ensure_version(app_id, version_string):
    versions = versions_of(app_id)
    version = next((v for v in versions if v["attributes"]["versionString"] == version_string), None)
    if version:
        return version["id"], f"있음 ({version_state(version)})"
    editable = [v for v in versions if version_state(v) in EDITABLE_VERSION_STATES]
    if len(versions) == 1 and editable:
        # 앱을 만들 때 생긴 첫 버전(1.0)의 번호를 빌드의 버전과 맞춘다
        old = editable[0]["attributes"]["versionString"]
        call("PATCH", f"/v1/appStoreVersions/{editable[0]['id']}", body={"data": {
            "type": "appStoreVersions", "id": editable[0]["id"], "attributes": {"versionString": version_string},
        }})
        return editable[0]["id"], f"첫 버전 번호를 {old} → {version_string}으로 고침"
    if editable:
        other = editable[0]["attributes"]["versionString"]
        raise ApiError(f"편집 중인 다른 버전({other})이 있어 {version_string}을 만들지 않았습니다")
    res = call("POST", "/v1/appStoreVersions", body={"data": {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version_string, "releaseType": "AFTER_APPROVAL"},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    return res["data"]["id"], "새로 만듦 (심사 통과 후 자동 출시)"


def ensure_version_texts(app_id, version_id, texts):
    """한국어 설명·키워드·프로모션 텍스트·URL. 첫 버전에는 '새로운 기능'을 넣을 수 없다."""
    first = len(versions_of(app_id)) <= 1
    done = []
    for loc in get_all(f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations"):
        locale = loc["attributes"]["locale"]
        lang = "ko" if locale.startswith("ko") else "en" if locale.startswith("en") else None
        if not lang:
            done.append(f"{locale} 건너뜀")
            continue
        want = {k: texts[lang][k] for k in ("description", "keywords", "promotionalText")}
        want["supportUrl"] = URLS["supportUrl"]
        want["marketingUrl"] = URLS["marketingUrl"]
        if not first:
            want["whatsNew"] = texts[lang]["whatsNew"]
        la = loc["attributes"]
        attrs = {k: v for k, v in want.items() if (la.get(k) or "").strip() != v}
        if attrs:
            call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", body={"data": {
                "type": "appStoreVersionLocalizations", "id": loc["id"], "attributes": attrs,
            }})
            done.append(f"{locale}: " + "·".join(attrs))
        else:
            done.append(f"{locale} 그대로")
    return ", ".join(done) or "현지화 없음"


def other_apps(app_id):
    return [a for a in get_all("/v1/apps", {"limit": 50}) if a["id"] != app_id]


def ensure_copyright(app_id, version_id):
    """저작권 표시가 비어 있으면 같은 계정의 다른 앱에서 가져온다 (연도만 올해로)."""
    version = call("GET", f"/v1/appStoreVersions/{version_id}")["data"]
    if version["attributes"].get("copyright"):
        return "있음"
    for other in other_apps(app_id):
        for v in sorted(versions_of(other["id"]), key=lambda v: v["attributes"].get("createdDate") or "", reverse=True):
            value = v["attributes"].get("copyright")
            if value:
                value = re.sub(r"\b20\d\d\b", time.strftime("%Y"), value, count=1)
                call("PATCH", f"/v1/appStoreVersions/{version_id}", body={"data": {
                    "type": "appStoreVersions", "id": version_id, "attributes": {"copyright": value},
                }})
                return "다른 앱에서 복사"
    raise ApiError("다른 앱에도 저작권 표시가 없습니다. App Store Connect에서 직접 적어 주세요")


def ensure_korean_info(app_id, texts):
    info = editable_app_info(app_id)
    done = []
    for loc in get_all(f"/v1/appInfos/{info['id']}/appInfoLocalizations"):
        if not loc["attributes"]["locale"].startswith("ko"):
            continue
        la = loc["attributes"]
        want = {"subtitle": texts["ko"]["subtitle"], "privacyPolicyUrl": URLS["privacyPolicyUrl"]}
        attrs = {k: v for k, v in want.items() if la.get(k) != v}
        if attrs:
            call("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {
                "type": "appInfoLocalizations", "id": loc["id"], "attributes": attrs,
            }})
            done.append(f"{la['locale']}: " + "·".join(attrs))
        else:
            done.append(f"{la['locale']} 그대로")
    return ", ".join(done) or "한국어 현지화 없음"


def ensure_categories(app_id):
    info = editable_app_info(app_id)
    current = {}
    for rel in CATEGORIES:
        cat = related(get_or_none(f"/v1/appInfos/{info['id']}/{rel}"))
        current[rel] = cat["id"] if cat else None
    if current == CATEGORIES:
        return "그대로 (게임 › 액션, 퍼즐)"
    call("PATCH", f"/v1/appInfos/{info['id']}", body={"data": {
        "type": "appInfos", "id": info["id"],
        "relationships": {rel: {"data": {"type": "appCategories", "id": cat}} for rel, cat in CATEGORIES.items()},
    }})
    return "게임 › 액션, 퍼즐"


def ensure_content_rights(app):
    want = "DOES_NOT_USE_THIRD_PARTY_CONTENT"
    if app["attributes"].get("contentRightsDeclaration") == want:
        return "그대로"
    call("PATCH", f"/v1/apps/{app['id']}", body={"data": {
        "type": "apps", "id": app["id"], "attributes": {"contentRightsDeclaration": want},
    }})
    return "제3자 콘텐츠 없음"


def ensure_build(app_id, version_id, version_string):
    builds = [b for b in builds_for(app_id, version_string)
              if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")]
    if not builds:
        raise ApiError(f"{version_string}의 처리 완료된 빌드가 없습니다 (TestFlight 처리 중일 수 있음)")
    newest = max(builds, key=lambda b: int(b["attributes"]["version"]) if b["attributes"]["version"].isdigit() else 0)
    current = related(get_or_none(f"/v1/appStoreVersions/{version_id}/build"))
    if current and current["id"] == newest["id"]:
        return f"빌드 {newest['attributes']['version']} 이미 연결됨"
    call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build",
         body={"data": {"type": "builds", "id": newest["id"]}})
    return f"빌드 {newest['attributes']['version']} 연결"


def ensure_review_detail(app_id, version_id, notes):
    detail = related(get_or_none(f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail"))
    if detail:
        da = detail["attributes"]
        attrs = {}
        if (da.get("notes") or "").strip() != notes:
            attrs["notes"] = notes
        if da.get("demoAccountRequired") is not False:
            attrs["demoAccountRequired"] = False
        missing = not all(da.get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail"))
        if attrs:
            call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", body={"data": {
                "type": "appStoreReviewDetails", "id": detail["id"], "attributes": attrs,
            }})
        if missing:
            raise ApiError("메모는 넣었지만 연락처가 비어 있습니다. App Store Connect › 앱 심사 정보에 적어 주세요")
        return "메모 갱신" if attrs else "그대로"

    # 새 버전에 심사 정보가 없으면 이전 버전의 연락처를 그대로 가져온다
    contact = None
    for v in sorted(versions_of(app_id), key=lambda v: v["attributes"].get("createdDate") or "", reverse=True):
        if v["id"] == version_id:
            continue
        prev = related(get_or_none(f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail"))
        if prev and prev["attributes"].get("contactEmail"):
            contact = {k: prev["attributes"].get(k) for k in
                       ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")}
            break
    if not contact:
        # 첫 버전이면 같은 계정의 다른 앱에 적어 둔 연락처를 쓴다
        for other in other_apps(app_id):
            for v in sorted(versions_of(other["id"]), key=lambda v: v["attributes"].get("createdDate") or "", reverse=True)[:3]:
                prev = related(get_or_none(f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail"))
                if prev and prev["attributes"].get("contactEmail"):
                    contact = {k: prev["attributes"].get(k) for k in
                               ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")}
                    break
            if contact:
                break
    if not contact:
        raise ApiError("심사 연락처를 찾지 못했습니다. App Store Connect › 앱 심사 정보에 직접 적어 주세요")
    call("POST", "/v1/appStoreReviewDetails", body={"data": {
        "type": "appStoreReviewDetails",
        "attributes": {**contact, "demoAccountRequired": False, "notes": notes},
        "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}},
    }})
    return "만듦 (연락처는 이전 버전이나 다른 앱에서 복사)"


def ensure_age_rating(app_id):
    decl = related(get_or_none(f"/v1/appInfos/{editable_app_info(app_id)['id']}/ageRatingDeclaration"))
    if not decl:
        raise ApiError("연령 등급 설문을 찾지 못했습니다")
    attrs = decl["attributes"]
    def patch(values):
        call("PATCH", f"/v1/ageRatingDeclarations/{decl['id']}", body={"data": {
            "type": "ageRatingDeclarations", "id": decl["id"], "attributes": values,
        }})

    want = {}
    for key, value in attrs.items():
        if key in AGE_RATING_SKIP:
            continue
        target = AGE_RATING.get(key, False if key in AGE_RATING_BOOLEANS or isinstance(value, bool) else "NONE")
        if value != target and not (value is not None and key not in AGE_RATING):
            want[key] = target
    if not want:
        return "그대로"
    try:
        patch(want)
        return f"{len(want)}개 항목 답함 (만화 폭력 약함, 광고 예, 나머지 없음)"
    except ApiError:
        pass
    # 한꺼번에 안 되면 하나씩: 예/아니요 항목인지 정도 항목인지 모르는 것은 둘 다 해 본다
    failed = []
    for key, target in want.items():
        other = "NONE" if target is False else False
        for value in [target] if key in AGE_RATING else [target, other]:
            try:
                patch({key: value})
                break
            except ApiError:
                continue
        else:
            failed.append(key)
    if failed:
        raise ApiError("답하지 못한 항목: " + ", ".join(failed))
    return f"{len(want)}개 항목 답함 (만화 폭력 약함, 광고 예, 나머지 없음)"


# MARK: - 영어 현지화

def upload_asset(create_path, create_type, relationship, parent_type, parent_id, file_path):
    data = open(file_path, "rb").read()
    res = call("POST", create_path, body={"data": {
        "type": create_type,
        "attributes": {"fileName": os.path.basename(file_path), "fileSize": len(data)},
        "relationships": {relationship: {"data": {"type": parent_type, "id": parent_id}}},
    }})
    created = res["data"]
    for op in created["attributes"].get("uploadOperations") or []:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=chunk, method=op["method"])
        for header in op.get("requestHeaders") or []:
            req.add_header(header["name"], header["value"])
        try:
            urllib.request.urlopen(req, timeout=120).read()
        except urllib.error.HTTPError as e:
            raise ApiError(f"{os.path.basename(file_path)} 업로드 실패 ({e.code})") from None
    call("PATCH", f"{create_path}/{created['id']}", body={"data": {
        "type": create_type, "id": created["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
    }})


def editable_app_info(app_id):
    live = {"READY_FOR_DISTRIBUTION", "READY_FOR_SALE", "REPLACED_WITH_NEW_INFO", "PROCESSING_FOR_DISTRIBUTION"}
    infos = get_all(f"/v1/apps/{app_id}/appInfos")
    editable = [i for i in infos if (i["attributes"].get("state") or i["attributes"].get("appStoreState")) not in live]
    if not editable:
        raise ApiError("편집할 수 있는 앱 정보가 없습니다 (새 버전을 먼저 만들어야 함)")
    return editable[0]


def ensure_english_info(app_id, info_texts):
    info = editable_app_info(app_id)
    locs = {l["attributes"]["locale"]: l for l in get_all(f"/v1/appInfos/{info['id']}/appInfoLocalizations")}
    korean = next((l for locale, l in locs.items() if locale.startswith("ko")), None)
    english = next((l for locale, l in locs.items() if locale.startswith("en")), None)
    names = [info_texts["name"]] + EN_NAME_FALLBACKS

    if english is None:
        privacy = (korean or {}).get("attributes", {}).get("privacyPolicyUrl") or URLS["privacyPolicyUrl"]
        last_error = None
        for name in names:
            try:
                call("POST", "/v1/appInfoLocalizations", body={"data": {
                    "type": "appInfoLocalizations",
                    "attributes": {"locale": "en-US", "name": name, "subtitle": info_texts["subtitle"],
                                   "privacyPolicyUrl": privacy},
                    "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}},
                }})
                return f"en-US 만듦: '{name}' / '{info_texts['subtitle']}'"
            except ApiError as e:
                last_error = e
                if "→ 409" not in str(e) or "subtitle" in str(e):
                    raise
        raise last_error

    # 영어 버전 문구를 만들면 이름이 한국어로 복사되어 생기므로 영어로 고친다
    ea = english["attributes"]
    done = []
    if ea.get("subtitle") != info_texts["subtitle"]:
        call("PATCH", f"/v1/appInfoLocalizations/{english['id']}", body={"data": {
            "type": "appInfoLocalizations", "id": english["id"], "attributes": {"subtitle": info_texts["subtitle"]},
        }})
        done.append(f"부제 '{info_texts['subtitle']}'")
    if ea.get("name") not in names:
        last_error = None
        for name in names:
            try:
                call("PATCH", f"/v1/appInfoLocalizations/{english['id']}", body={"data": {
                    "type": "appInfoLocalizations", "id": english["id"], "attributes": {"name": name},
                }})
                done.append(f"이름 '{name}'")
                last_error = None
                break
            except ApiError as e:
                last_error = e
                if "→ 409" not in str(e):
                    raise
        if last_error:
            raise last_error
    return ", ".join(done) or f"그대로 ('{ea.get('name')}' / '{ea.get('subtitle')}')"


def ensure_english_version(version_id, texts):
    locs = get_all(f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations")
    english = next((l for l in locs if l["attributes"]["locale"].startswith("en")), None)
    korean = next((l for l in locs if l["attributes"]["locale"].startswith("ko")), None)
    done = []
    if not english:
        ka = (korean or {}).get("attributes", {})
        res = call("POST", "/v1/appStoreVersionLocalizations", body={"data": {
            "type": "appStoreVersionLocalizations",
            "attributes": {
                "locale": "en-US",
                "description": texts["en"]["description"],
                "keywords": texts["en"]["keywords"],
                "promotionalText": texts["en"]["promotionalText"],
                "supportUrl": ka.get("supportUrl") or URLS["supportUrl"],
                "marketingUrl": ka.get("marketingUrl") or URLS["marketingUrl"],
            },
            "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}},
        }})
        english = res["data"]
        done.append("문구 만듦")
    else:
        done.append("문구 있음")

        ea = english["attributes"]
        want = {"description": texts["en"]["description"], "keywords": texts["en"]["keywords"],
                "promotionalText": texts["en"]["promotionalText"]}
        attrs = {k: v for k, v in want.items() if (ea.get(k) or "").strip() != v}
        if attrs:
            call("PATCH", f"/v1/appStoreVersionLocalizations/{english['id']}", body={"data": {
                "type": "appStoreVersionLocalizations", "id": english["id"], "attributes": attrs,
            }})
            done[-1] = "문구 고침: " + "·".join(attrs)
    return ", ".join(done)


def replace_screenshots(app_id, version_string, shots_dir):
    """한국어·영어 스크린샷을 shots_dir/ko, shots_dir/en 의 png(이름순)로 모두 바꾼다."""
    version = next((v for v in versions_of(app_id) if v["attributes"]["versionString"] == version_string), None)
    if not version:
        raise ApiError(f"{version_string} 버전이 없습니다")
    state = version_state(version)
    if state not in EDITABLE_VERSION_STATES:
        raise ApiError(f"지금은 스크린샷을 바꿀 수 없는 상태입니다 ({state})")
    done = []
    for loc in get_all(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations"):
        locale = loc["attributes"]["locale"]
        lang = "ko" if locale.startswith("ko") else "en" if locale.startswith("en") else None
        folder = os.path.join(shots_dir, lang) if lang else None
        if not folder or not os.path.isdir(folder):
            done.append(f"{locale} 건너뜀")
            continue
        files = sorted(f for f in os.listdir(folder) if f.endswith(".png"))
        if not files:
            done.append(f"{locale} 파일 없음")
            continue
        sets = get_all(f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")
        display_type = sets[0]["attributes"]["screenshotDisplayType"] if sets else SCREENSHOT_TYPE
        target = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == display_type), None)
        if not target:
            target = call("POST", "/v1/appScreenshotSets", body={"data": {
                "type": "appScreenshotSets",
                "attributes": {"screenshotDisplayType": display_type},
                "relationships": {"appStoreVersionLocalization": {
                    "data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}},
            }})["data"]
        old = get_all(f"/v1/appScreenshotSets/{target['id']}/appScreenshots")
        for shot in old:
            call("DELETE", f"/v1/appScreenshots/{shot['id']}")
        for name in files:
            upload_asset("/v1/appScreenshots", "appScreenshots", "appScreenshotSet", "appScreenshotSets",
                         target["id"], os.path.join(folder, name))
        done.append(f"{locale}: {len(old)}장 → {len(files)}장 ({display_type})")
    return ", ".join(done)


# MARK: - 실행

def apply(app, version_string):
    app_id = app["id"]
    texts = store_texts()
    step("콘텐츠 권한", ensure_content_rights, app)
    step("가격", ensure_app_price, app_id)
    step("판매 국가", ensure_app_availability, app_id)
    version = step(f"버전 {version_string}", ensure_version, app_id, version_string)
    if version:
        version_id = version[0]
        step("한국어 부제·개인정보 처리방침 URL", ensure_korean_info, app_id, texts)
        step("한국어 설명·키워드·URL", ensure_version_texts, app_id, version_id, texts)
        step("카테고리", ensure_categories, app_id)
        step("연령 등급", ensure_age_rating, app_id)
        step("저작권", ensure_copyright, app_id, version_id)
        step("영어 설명·키워드", ensure_english_version, version_id, texts)
        step("영어 앱 이름·부제", ensure_english_info, app_id, texts["en"])
        step("앱 심사 정보", ensure_review_detail, app_id, version_id, texts["reviewNotes"])
        step("빌드 연결", ensure_build, app_id, version_id, version_string)

    lines = [f"## App Store Connect: {app['attributes'].get('name')} {version_string}", "",
             "| | 단계 | 결과 |", "|---|---|---|"]
    for mark, name, detail in RESULTS:
        flat = str(detail).replace("|", "/").replace("\n", " ")
        lines.append(f"| {mark} | {name} | {flat} |")
    lines += ["", "사람이 해야 하는 일: 앱 개인정보 보호 답하기, 심사 제출 (docs/APP_STORE.md)."]
    summary(lines)
    return all(mark == "✅" for mark, _, _ in RESULTS)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--mode", choices=["inspect", "apply", "submit", "screenshots"], default="inspect")
    parser.add_argument("--shots-dir", default="screenshots")
    args = parser.parse_args()

    app = find_app(args.bundle_id)
    if args.mode == "screenshots":
        ok = step("스크린샷 바꾸기", replace_screenshots, app["id"], args.version, args.shots_dir) is not None
        if not ok:
            sys.exit(1)
        return
    if args.mode == "submit":
        ok = step("앱 버전 심사 제출", submit_version, app["id"], args.version) is not None
        print("\n== 제출 후 상태")
        inspect(app, args.version)
        if not ok:
            sys.exit(1)
        return
    if args.mode == "inspect":
        inspect(app, args.version)
        return
    ok = apply(app, args.version)
    print("\n== 적용 후 상태")
    inspect(app, args.version)
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
