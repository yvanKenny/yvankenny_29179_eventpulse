# =====================================================================
# Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
# Group   : Tuesday (tue)           | Project    : EventPulse
# Phase VII - takes the 8 innovation screenshots from the LIVE app
# Needs   : the app running (streamlit run innovation/app.py) and connected
#           to tue_29179_yvan_eventpulse_db; Microsoft Edge installed.
# Run     : python innovation/take_screenshots.py
# Passwords are typed when asked (hidden) and are never written anywhere.
# NOTE: on a weekend the booking step really saves a TENTATIVE booking
#       (the rule allows it); on a weekday the trigger refuses it.
# =====================================================================

import getpass
import pathlib
import sys

from playwright.sync_api import sync_playwright, TimeoutError as PwTimeout

APP = "http://localhost:8501"
OUT = pathlib.Path(__file__).resolve().parent / "screenshots"
ATTACK = "x' OR '1'='1' --"
OUT.mkdir(exist_ok=True)


def shot(page, name):
    page.wait_for_timeout(2500)                 # let charts finish drawing
    page.screenshot(path=str(OUT / name))
    print("saved", OUT / name)


def wait_idle(page):
    """Wait until Streamlit has finished re-running the script."""
    page.wait_for_timeout(800)
    try:
        page.locator('[data-testid="stStatusWidget"]').wait_for(state="hidden", timeout=60000)
    except PwTimeout:
        pass


def login(page, user, password):
    page.goto(APP)
    page.get_by_role("textbox", name="Password").wait_for(timeout=30000)
    page.locator('[data-testid="stSelectbox"]').first.click()
    page.get_by_role("option", name=user, exact=True).click()
    page.get_by_role("textbox", name="Password").fill(password)
    page.get_by_role("button", name="Connect").click()
    try:
        page.locator('[data-testid="stSidebar"]').get_by_text("Log out").wait_for(timeout=60000)
    except PwTimeout:
        page.screenshot(path=str(OUT / f"_login_failed_{user}.png"))
        sys.exit(f"Login as {user} failed - see screenshots/_login_failed_{user}.png")
    wait_idle(page)


def go(page, label):
    page.locator('[data-testid="stSidebar"]').get_by_text(label, exact=True).click()
    wait_idle(page)


def logout(page):
    page.locator('[data-testid="stSidebar"]').get_by_role("button", name="Log out").click()
    page.get_by_role("button", name="Connect").wait_for(timeout=30000)


def main():
    users = ("EP_VIEWER01", "EP_CLERK01", "EP_MANAGER01")
    if sys.stdin.isatty():
        pw = {u: getpass.getpass(f"Password for {u}: ") for u in users}
    else:                                   # piped in, one per line (Windows getpass cannot read a pipe)
        pw = {u: sys.stdin.readline().rstrip("\r\n") for u in users}
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=False)
        page = browser.new_page(viewport={"width": 1440, "height": 1000}, color_scheme="light")

        # 01 login page
        page.goto(APP)
        page.get_by_role("button", name="Connect").wait_for(timeout=30000)
        shot(page, "01_login.png")

        # 02-03 viewer
        login(page, "EP_VIEWER01", pw["EP_VIEWER01"])
        page.get_by_text("Reservations per month").wait_for(timeout=60000)
        shot(page, "02_dashboard.png")
        go(page, "Public calendar")
        page.get_by_text("bookings (max 500 shown)").wait_for(timeout=60000)
        shot(page, "03_calendar.png")
        logout(page)

        # 04/05 booking and 06 injection, as the clerk
        login(page, "EP_CLERK01", pw["EP_CLERK01"])
        go(page, "Book facilities")
        page.get_by_role("button", name="Book").wait_for(timeout=60000)
        ms = page.locator('[data-testid="stMultiSelect"]')
        for grove in ("Washington Picnic Grove 01", "Washington Picnic Grove 02"):
            ms.click()
            page.get_by_role("option", name=grove, exact=True).click()
            page.keyboard.press("Escape")
            wait_idle(page)
        page.get_by_role("button", name="Book").click()
        result = page.get_by_text("Refused by the database").or_(page.get_by_text("Saved: event"))
        result.first.wait_for(timeout=60000)
        result.first.scroll_into_view_if_needed()
        refused = page.get_by_text("Refused by the database").count() > 0
        shot(page, "04_booking_refused_weekday.png" if refused else "05_booking_saved_weekend.png")

        go(page, "Facility search")
        box = page.get_by_role("textbox", name="Name contains")
        box.fill(ATTACK)
        box.press("Enter")
        wait_idle(page)
        page.get_by_text("facilities", exact=False).first.wait_for(timeout=60000)
        shot(page, "06_injection_attempt.png")
        logout(page)

        # 07-08 manager
        login(page, "EP_MANAGER01", pw["EP_MANAGER01"])
        go(page, "Audit monitor")
        page.get_by_text("Latest attempts").wait_for(timeout=60000)
        shot(page, "07_audit_monitor.png")
        go(page, "Approvals")
        page.get_by_role("button", name="Change status").wait_for(timeout=60000)
        shot(page, "08_approvals.png")          # shows the queue; no status is changed
        logout(page)
        browser.close()

    print("\nDone. The weekday/weekend booking screenshot you did not get today: run again on the other kind of day.")


if __name__ == "__main__":
    main()
