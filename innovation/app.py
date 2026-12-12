# =====================================================================
# Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
# Group   : Tuesday (tue)           | Project    : EventPulse
# Phase VII - Innovation: EventPulse booking desk and dashboard
# Tool    : Python 3.10+ with Streamlit and python-oracledb (thin mode)
# Run     : streamlit run innovation/app.py
# =====================================================================
# The app NEVER writes to a table directly. It logs in as a staff user
# (EP_VIEWER01 / EP_CLERK01 / EP_MANAGER01) who has no table privileges
# and calls the PL/SQL procedures of Phase V. The Phase VI triggers still
# run, so on a weekday or public holiday the booking is refused and the
# attempt appears in AUDIT_LOG under the staff user's name.
# Every value typed by the user is sent as a BIND variable (never pasted
# into SQL), so it cannot change the SQL that runs.
# No password is stored: it is typed on the login form.
# =====================================================================

import datetime as dt
import os

import oracledb
import pandas as pd
import streamlit as st

# ---------- configuration (no secrets here) ----------
DEFAULT_DSN = "localhost:1521/tue_29179_yvan_eventpulse_db"
DSN = os.environ.get("EP_DSN", DEFAULT_DSN)          # host:port/service, not a secret
SCHEMA = (os.environ.get("EP_SCHEMA") or "YVAN_ADMIN").upper()

st.set_page_config(page_title="EventPulse - booking desk", page_icon="📅", layout="wide")


# ---------- database helpers ----------
def get_conn():
    return st.session_state.get("conn")


def query_df(sql, binds=None):
    """Run a SELECT with bind variables and return a DataFrame."""
    with get_conn().cursor() as cur:
        cur.execute(sql, binds or {})
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def friendly(err: oracledb.DatabaseError) -> str:
    """Turn 'ORA-20100: INSERT on ... refused: ...' into the text after the code."""
    e = err.args[0]
    msg = getattr(e, "message", str(e)).split("\n")[0]
    if msg.startswith("ORA-") and ": " in msg:
        code, text = msg.split(": ", 1)
        return f"{text}  ({code})"
    return msg


def role_names():
    """Roles enabled in this session, including roles granted through other roles."""
    try:
        return set(query_df("SELECT role FROM session_roles")["role"])
    except oracledb.DatabaseError:
        return set()


def obj(name: str) -> str:
    """Schema-qualified object name. Names are constants of this program, never user input."""
    return f"{SCHEMA}.{name}"


# ---------- login ----------
def login_form():
    st.title("EventPulse - Chicago park venue booking")
    st.caption("Yvan Kenny RUHUMURIZA · 29179 · INSY 8311 · live on PDB tue_29179_yvan_eventpulse_db")
    with st.form("login"):
        user = st.selectbox("Staff account", ["EP_VIEWER01", "EP_CLERK01", "EP_MANAGER01"])
        password = st.text_input("Password", type="password")
        dsn = st.text_input("Database (host:port/service)", value=DSN)
        if st.form_submit_button("Connect"):
            try:
                conn = oracledb.connect(user=user, password=password, dsn=dsn)
                conn.module = "EventPulse Streamlit"          # appears in AUDIT_LOG.client_module
                st.session_state["conn"] = conn
                st.session_state["user"] = user
                st.rerun()
            except oracledb.DatabaseError as err:
                st.error(f"Login refused: {friendly(err)}")


def sidebar(roles):
    conn = get_conn()
    with st.sidebar:
        info = query_df("SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS usr, "
                        "TO_CHAR(SYSDATE,'Dy YYYY-MM-DD HH24:MI','NLS_DATE_LANGUAGE=ENGLISH') AS now FROM dual")
        st.markdown(f"**PDB:** `{info.pdb[0]}`  \n**User:** `{info.usr[0]}`  \n**Now:** {info.now[0]}")
        st.caption("Roles: " + (", ".join(sorted(r for r in roles if r.startswith("EP_"))) or "none"))
        # the Phase VI rule, asked from the database
        try:
            with conn.cursor() as cur:
                reason = cur.callfunc(obj("fn_restriction_reason"), str, [None])
            if reason:
                st.warning(f"Changes are refused today: {reason}")
            else:
                st.success("Changes are allowed today (weekend, no holiday).")
        except oracledb.DatabaseError:
            st.info("Booking rule: changes only on weekends that are not public holidays.")
        pages = ["Dashboard", "Public calendar"]
        if "EP_CLERK_ROLE" in roles:
            pages += ["Book facilities", "Find a free date", "Facility search"]
        if "EP_MANAGER_ROLE" in roles:
            pages += ["Approvals", "Audit monitor"]
        page = st.radio("Page", pages)
        if st.button("Log out"):
            conn.close()
            st.session_state.clear()
            st.rerun()
    return page


# ---------- pages ----------
def page_dashboard():
    st.header("Dashboard")
    years = query_df(f"SELECT DISTINCT EXTRACT(YEAR FROM usage_month) AS y FROM {obj('vw_facility_monthly_usage')} ORDER BY 1")
    year = st.selectbox("Year", years["y"].astype(int).tolist()[::-1])

    kpi = query_df(f"SELECT SUM(events) AS events, SUM(reservations) AS reservations, "
                   f"ROUND(SUM(reservations * approved_pct) / NULLIF(SUM(reservations), 0), 1) AS approved_pct "
                   f"FROM {obj('vw_event_type_summary')}")
    monthly = query_df(f"SELECT usage_month, SUM(reservations) AS reservations, SUM(booked_days) AS booked_days, "
                       f"COUNT(DISTINCT facility_id) AS facilities_used "
                       f"FROM {obj('vw_facility_monthly_usage')} "
                       f"WHERE usage_month >= TO_DATE(:y || '-01-01','YYYY-MM-DD') "
                       f"  AND usage_month <  ADD_MONTHS(TO_DATE(:y || '-01-01','YYYY-MM-DD'), 12) "
                       f"GROUP BY usage_month ORDER BY usage_month", {"y": str(year)})

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Events (all years)", f"{int(kpi.events[0]):,}")
    c2.metric("Reservations (all years)", f"{int(kpi.reservations[0]):,}")
    c3.metric("Approved or completed", f"{kpi.approved_pct[0]} %")
    c4.metric(f"Reservations in {year}", f"{int(monthly.reservations.sum()):,}")

    st.subheader(f"Reservations per month, {year}")
    if not monthly.empty:
        st.line_chart(monthly.set_index("usage_month")[["reservations"]])

    top = query_df(f"SELECT * FROM (SELECT facility_name, SUM(reservations) AS reservations "
                   f"FROM {obj('vw_facility_monthly_usage')} "
                   f"WHERE EXTRACT(YEAR FROM usage_month) = :y GROUP BY facility_name ORDER BY 2 DESC) "
                   f"WHERE ROWNUM <= 10", {"y": year})
    types = query_df(f"SELECT * FROM (SELECT category_name || ' - ' || type_name AS permit_type, reservations, approved_pct "
                     f"FROM {obj('vw_event_type_summary')} ORDER BY reservations DESC) WHERE ROWNUM <= 10")
    a, b = st.columns(2)
    with a:
        st.subheader(f"Busiest facilities, {year}")
        st.bar_chart(top.set_index("facility_name"))
    with b:
        st.subheader("Most requested permit types (all years)")
        st.dataframe(types, hide_index=True, use_container_width=True)


def page_calendar():
    st.header("Public calendar (approved bookings)")
    c1, c2, c3 = st.columns(3)
    park = c1.number_input("Park number (0 = all)", min_value=0, value=21, step=1)
    start = c2.date_input("From", dt.date(2019, 6, 1))
    end = c3.date_input("To", dt.date(2019, 6, 30))
    df = query_df(f"SELECT start_date, end_date, facility_name, park_id, event_name, type_name, exclusive_use "
                  f"FROM {obj('vw_public_calendar')} "
                  f"WHERE (:park = 0 OR park_id = :park) AND start_date <= :e AND end_date >= :s "
                  f"ORDER BY start_date, facility_name FETCH FIRST 500 ROWS ONLY",
                  {"park": int(park), "s": start, "e": end})
    st.caption(f"{len(df)} bookings (max 500 shown). Requestor codes are not shown on the public calendar.")
    st.dataframe(df, hide_index=True, use_container_width=True)


def search_facilities(text, park=None, sort="NAME"):
    with get_conn().cursor() as cur:
        out = cur.var(oracledb.DB_TYPE_CURSOR)
        cur.callproc(obj("prc_search_facilities"), [text, park, sort, out])
        rows = out.getvalue().fetchall()
    return pd.DataFrame(rows, columns=["facility_id", "facility_name", "park_id"])


def page_book():
    st.header("Book facilities for an event")
    st.caption("Calls pkg_ep_booking.book_event: the event and ALL its facilities are saved together, or nothing is.")
    types = query_df(f"SELECT category_name, type_name FROM {obj('vw_event_type_summary')} ORDER BY 1, 2")
    search = st.text_input("Search facilities", "Washington Picnic Grove")
    found = search_facilities(search) if search else pd.DataFrame(columns=["facility_name"])
    with st.form("book"):
        c1, c2 = st.columns(2)
        requestor = c1.text_input("Requestor code", "REQ-00124")
        organization = c2.text_input("Organization (optional)", "")
        permit = st.selectbox("Permit type", (types.category_name + " - " + types.type_name).tolist())
        name = st.text_input("Event name", "Community picnic")
        order_no = st.number_input("Order number (0 = none)", min_value=0, value=0, step=1)
        facilities = st.multiselect("Facilities", found["facility_name"].tolist())
        c3, c4, c5 = st.columns(3)
        start = c3.date_input("Start", dt.date.today() + dt.timedelta(days=30))
        end = c4.date_input("End", dt.date.today() + dt.timedelta(days=30))
        exclusive = c5.selectbox("Use", ["Y - exclusive", "N - shared"])[0]
        submitted = st.form_submit_button("Book")
    if submitted:
        category, type_name = permit.split(" - ", 1)
        block = f"""
            DECLARE
              v_list  {obj('pkg_ep_booking')}.t_facility_names := {obj('pkg_ep_booking')}.t_facility_names();
              v_i     PLS_INTEGER := 1;
              v_item  VARCHAR2(200);
            BEGIN
              LOOP
                v_item := REGEXP_SUBSTR(:names, '[^|]+', 1, v_i);
                EXIT WHEN v_item IS NULL;
                v_list.EXTEND; v_list(v_list.COUNT) := v_item; v_i := v_i + 1;
              END LOOP;
              {obj('pkg_ep_booking')}.book_event(:req, :org, :cat, :typ, :name, :ord, v_list,
                                                 :s, :e, :excl, :event_id, :made);
            END;"""
        conn = get_conn()
        try:
            with conn.cursor() as cur:
                event_id = cur.var(int)
                made = cur.var(int)
                cur.execute(block, {"names": "|".join(facilities), "req": requestor, "org": organization or None,
                                    "cat": category, "typ": type_name, "name": name,
                                    "ord": int(order_no) or None, "s": start, "e": end, "excl": exclusive,
                                    "event_id": event_id, "made": made})
            conn.commit()
            st.success(f"Saved: event {event_id.getvalue()} with {made.getvalue()} reservation(s), status TENTATIVE.")
        except oracledb.DatabaseError as err:
            conn.rollback()
            st.error(f"Refused by the database: {friendly(err)}")


def page_next_free():
    st.header("Find the next free date")
    st.caption("Calls prc_next_free_start (IN OUT parameter).")
    with st.form("free"):
        facility = st.text_input("Facility name", "Washington Picnic Grove 01")
        days = st.number_input("Days needed", min_value=1, max_value=367, value=1)
        wanted = st.date_input("Earliest start", dt.date.today())
        ok = st.form_submit_button("Search")
    if ok:
        try:
            with get_conn().cursor() as cur:
                d = cur.var(oracledb.DB_TYPE_DATE)
                d.setvalue(0, dt.datetime.combine(wanted, dt.time()))
                cur.callproc(obj("prc_next_free_start"), [facility, int(days), d, "Y"])
            st.success(f"{facility} is free from {d.getvalue():%A %Y-%m-%d} for {days} day(s).")
        except oracledb.DatabaseError as err:
            st.error(friendly(err))


def page_search():
    st.header("Facility search")
    st.caption("prc_search_facilities: bind variables + whitelisted sort. Try typing  x' OR '1'='1' --")
    c1, c2, c3 = st.columns(3)
    text = c1.text_input("Name contains", "beach")
    park = c2.number_input("Park (0 = any)", min_value=0, value=0)
    sort = c3.selectbox("Sort by", ["NAME", "PARK", "ID"])
    try:
        df = search_facilities(text, int(park) or None, sort)
        st.write(f"{len(df)} facilities")
        st.dataframe(df, hide_index=True, use_container_width=True)
    except oracledb.DatabaseError as err:
        st.error(friendly(err))


def page_approvals():
    st.header("Approve or deny requests")
    st.caption("Calls prc_change_status; only changes allowed by PERMIT_STATUS_TRANSITION succeed.")
    df = query_df(f"SELECT reservation_id, start_date, end_date, facility_name, event_name, requestor_code, status_name "
                  f"FROM {obj('vw_reservation_details')} "
                  f"WHERE status_name IN ('Tentative','On Hold','Waiting Decision') "
                  f"ORDER BY start_date DESC FETCH FIRST 200 ROWS ONLY")
    st.dataframe(df, hide_index=True, use_container_width=True)
    with st.form("status"):
        c1, c2 = st.columns(2)
        rid = c1.number_input("Reservation id", min_value=1, step=1,
                              value=int(df.reservation_id.iloc[0]) if not df.empty else 1)
        new = c2.selectbox("New status", ["APPROVED", "ON_HOLD", "WAITING_DECISION", "STAGE_DENIED", "DENIED", "CANCELLED"])
        ok = st.form_submit_button("Change status")
    if ok:
        conn = get_conn()
        try:
            with conn.cursor() as cur:
                old = cur.var(str)
                cur.callproc(obj("prc_change_status"), [int(rid), new, old])
            conn.commit()
            st.success(f"Reservation {rid}: {old.getvalue()} -> {new}")
        except oracledb.DatabaseError as err:
            conn.rollback()
            st.error(f"Refused by the database: {friendly(err)}")


def page_audit():
    st.header("Audit monitor")
    days = st.slider("Last N days", 1, 90, 14)
    kpi = query_df(f"SELECT COUNT(*) AS attempts, SUM(CASE WHEN result='DENIED' THEN 1 ELSE 0 END) AS denied, "
                   f"COUNT(DISTINCT db_user) AS users FROM {obj('audit_log')} "
                   f"WHERE action_time >= SYSTIMESTAMP - NUMTODSINTERVAL(:d, 'DAY')", {"d": days})
    c1, c2, c3 = st.columns(3)
    c1.metric("Attempts", int(kpi.attempts[0] or 0))
    c2.metric("Denied", int(kpi.denied[0] or 0))
    c3.metric("Users", int(kpi.users[0] or 0))

    per_day = query_df(f"SELECT TRUNC(action_time) AS day, db_user, COUNT(*) AS denied FROM {obj('audit_log')} "
                       f"WHERE result = 'DENIED' AND action_time >= SYSTIMESTAMP - NUMTODSINTERVAL(:d, 'DAY') "
                       f"GROUP BY TRUNC(action_time), db_user ORDER BY 1", {"d": days})
    st.subheader("Denied attempts per user per day")
    if not per_day.empty:
        st.bar_chart(per_day.pivot_table(index="day", columns="db_user", values="denied", fill_value=0))
    else:
        st.write("No denied attempts in this period.")

    st.subheader("Latest attempts")
    latest = query_df(f"SELECT audit_id, db_user, action_time, TO_CHAR(checked_date,'Dy YYYY-MM-DD','NLS_DATE_LANGUAGE=ENGLISH') AS checked_day, "
                      f"simulated, table_name, operation, result, rows_affected, reason, client_module "
                      f"FROM {obj('audit_log')} ORDER BY audit_id DESC FETCH FIRST 100 ROWS ONLY")
    st.dataframe(latest, hide_index=True, use_container_width=True)


# ---------- main ----------
if get_conn() is None:
    login_form()
else:
    roles = role_names()
    choice = sidebar(roles)
    try:
        {"Dashboard": page_dashboard, "Public calendar": page_calendar, "Book facilities": page_book,
         "Find a free date": page_next_free, "Facility search": page_search,
         "Approvals": page_approvals, "Audit monitor": page_audit}[choice]()
    except oracledb.DatabaseError as err:
        st.error(f"The database refused this page for {st.session_state.get('user')}: {friendly(err)}")
