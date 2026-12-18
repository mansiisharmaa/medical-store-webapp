"""Load the sample data into the shared Firestore database.

Run from the project root:  python tool/seed_firestore.py

It does the same thing as Settings -> Reset demo data in the app: every
medicine, supplier, sale and purchase in Firestore is replaced by the sample
data in assets/data/seed.json, with dates worked out from today.

Sign-in details are read from seed/staff_login.json, which is not committed.
The first run can create that staff account; that step needs the admin login
of the DealConnect project, read from --admin-logins.
"""

import argparse
import datetime as dt
import json
import pathlib
import re
import secrets
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = "bag-project-383a4"
PREFIX = "medistore_"
DOCS = f"projects/{PROJECT}/databases/(default)/documents"
FIRESTORE = "https://firestore.googleapis.com/v1/"
AUTH = "https://identitytoolkit.googleapis.com/v1/accounts:"
LOGIN_FILE = ROOT / "seed" / "staff_login.json"


def api_key():
    text = (ROOT / "lib" / "firebase_options.dart").read_text(encoding="utf-8")
    web = text.split("FirebaseOptions web", 1)[1]
    return re.search(r"apiKey: '([^']+)'", web).group(1)


def call(url, body=None, token=None, method=None):
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            return res.status, json.loads(res.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as e:
        try:
            detail = json.loads(e.read().decode("utf-8"))
        except ValueError:
            detail = {}
        return e.code, detail


def auth(action, key, email, password):
    status, body = call(
        f"{AUTH}{action}?key={key}",
        {"email": email, "password": password, "returnSecureToken": True},
    )
    if status != 200:
        return None, body.get("error", {}).get("message", str(status))
    return body, None


def value(v):
    if v is None:
        return {"nullValue": None}
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, float):
        return {"doubleValue": v}
    if isinstance(v, str):
        return {"stringValue": v}
    if isinstance(v, list):
        return {"arrayValue": {"values": [value(x) for x in v]}}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: value(x) for k, x in v.items()}}}
    raise TypeError(type(v))


def iso(d):
    return d.strftime("%Y-%m-%dT%H:%M:%S.000")


def build_docs(now):
    """The sample data as {collection: {id: fields}}, dated from [now]."""
    seed = json.loads((ROOT / "assets" / "data" / "seed.json").read_text(encoding="utf-8"))
    today = dt.datetime(now.year, now.month, now.day)
    price = ("purchasePrice", "mrp")

    def line(i):
        return {
            "medicineId": i["medicineId"],
            "name": i["name"],
            "quantity": i["quantity"],
            "price": float(i["price"]),
        }

    medicines = {}
    for m in seed["medicines"]:
        d = {k: v for k, v in m.items() if k != "expiryInDays"}
        d["expiry"] = iso(today + dt.timedelta(days=m["expiryInDays"]))
        for k in price:
            d[k] = float(d[k])
        medicines[m["id"]] = d

    sales = {}
    clamp = 0
    for s in seed["sales"]:
        date = today - dt.timedelta(days=s["daysAgo"]) + dt.timedelta(minutes=s["minuteOfDay"])
        if date > now:
            clamp += 1
            date = now - dt.timedelta(minutes=3 * clamp)
        sales[s["id"]] = {
            "id": s["id"],
            "date": iso(date),
            "customer": s["customer"],
            "payment": s["payment"],
            "discountPercent": float(s["discountPercent"]),
            "items": [line(i) for i in s["items"]],
        }

    purchases = {}
    for p in seed["purchases"]:
        date = today - dt.timedelta(days=p["daysAgo"]) + dt.timedelta(minutes=p["minuteOfDay"])
        purchases[p["id"]] = {
            "id": p["id"],
            "date": iso(date),
            "supplierId": p["supplierId"],
            "invoiceNo": p["invoiceNo"],
            "items": [line(i) for i in p["items"]],
        }

    return {
        "medicines": medicines,
        "suppliers": {s["id"]: s for s in seed["suppliers"]},
        "sales": sales,
        "purchases": purchases,
        "meta": {"settings": {"storeName": "MediStore Pharmacy", "categories": seed["categories"]}},
    }


def list_ids(collection, token=None):
    ids, page = [], ""
    while True:
        url = f"{FIRESTORE}{DOCS}/{PREFIX}{collection}?pageSize=300&mask.fieldPaths=id{page}"
        status, body = call(url, token=token)
        if status != 200:
            raise SystemExit(f"Could not list {collection}: {status} {body.get('error', {}).get('message', '')}")
        ids += [d["name"].rsplit("/", 1)[1] for d in body.get("documents", [])]
        if "nextPageToken" not in body:
            return ids
        page = "&pageToken=" + body["nextPageToken"]


def ensure_staff(key, admin_logins):
    """Returns (email, password) of the staff account, creating it if needed."""
    if LOGIN_FILE.exists():
        saved = json.loads(LOGIN_FILE.read_text(encoding="utf-8"))
        return saved["email"], saved["password"]

    email = "pharmacist.demo@example.com"
    password = secrets.token_urlsafe(12)
    body, err = auth("signUp", key, email, password)
    if body is None:
        raise SystemExit(f"Could not create the staff account: {err}")
    uid = body["localId"]
    LOGIN_FILE.parent.mkdir(exist_ok=True)
    (LOGIN_FILE.parent / ".gitignore").write_text("staff_login.json\n", encoding="utf-8")
    LOGIN_FILE.write_text(
        json.dumps(
            {
                "_about": "Staff sign-in for the Medical Store apps. Fictional account. Not committed.",
                "email": email,
                "password": password,
                "uid": uid,
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    print(f"Created the staff account {email} (uid {uid}).")

    # Only a DealConnect admin may add someone to the staff list.
    logins = json.loads(pathlib.Path(admin_logins).read_text(encoding="utf-8"))
    admin = logins["accounts"]["admin_demo"]
    admin_body, err = auth("signInWithPassword", key, admin["email"], admin["password"])
    if admin_body is None:
        raise SystemExit(f"Could not sign in as the admin: {err}")
    status, res = call(
        f"{FIRESTORE}{DOCS}/{PREFIX}staff/{uid}",
        {"fields": {"email": value(email), "role": value("staff")}},
        token=admin_body["idToken"],
        method="PATCH",
    )
    if status != 200:
        raise SystemExit(f"Could not add the account to the staff list: {status} {res}")
    print("Added it to the staff list.")
    return email, password


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--admin-logins", default=str(ROOT.parent / "dealconnect_moblieapp" / "seed" / "demo_logins.json"))
    parser.add_argument("--check-only", action="store_true", help="only report what is in Firestore")
    args = parser.parse_args()

    key = api_key()
    if args.check_only:
        for c in ("medicines", "suppliers", "sales", "purchases", "meta"):
            print(f"{c}: {len(list_ids(c))} documents (read without signing in)")
        status, _ = call(
            f"{FIRESTORE}{DOCS}/{PREFIX}medicines/1?updateMask.fieldPaths=quantity",
            {"fields": {"quantity": value(0)}},
            method="PATCH",
        )
        print(f"write without signing in: HTTP {status} ({'refused' if status == 403 else 'NOT refused'})")
        return

    email, password = ensure_staff(key, args.admin_logins)
    body, err = auth("signInWithPassword", key, email, password)
    if body is None:
        raise SystemExit(f"Could not sign in as staff: {err}")
    token = body["idToken"]

    docs = build_docs(dt.datetime.now().replace(microsecond=0))
    writes = []
    for collection, items in docs.items():
        keep = {str(i) for i in items}
        for old in list_ids(collection, token):
            if old not in keep:
                writes.append({"delete": f"{DOCS}/{PREFIX}{collection}/{old}"})
        for doc_id, fields in items.items():
            writes.append(
                {
                    "update": {
                        "name": f"{DOCS}/{PREFIX}{collection}/{doc_id}",
                        "fields": {k: value(v) for k, v in fields.items()},
                    }
                }
            )

    for start in range(0, len(writes), 400):
        status, res = call(f"{FIRESTORE}{DOCS}:commit", {"writes": writes[start : start + 400]}, token=token)
        if status != 200:
            raise SystemExit(f"Write failed: {status} {res.get('error', {}).get('message', res)}")
    print(f"Wrote {len(writes)} changes.")
    for collection, items in docs.items():
        print(f"  {collection}: {len(items)}")


if __name__ == "__main__":
    sys.exit(main())
