# Phase VI: SQL Trace and TKPROF

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday · **PDB:** `tue_29179_yvan_eventpulse_db`

## 1. Produce the two trace files

```sql
-- from the repository folder
sqlplus yvan_admin/<your_password>@//localhost:1521/tue_29179_yvan_eventpulse_db
SQL> @trace/trace_transactions.sql
```

The script prints the full path of each trace file, for example
`/opt/oracle/diag/rdbms/<cdb>/<cdb>/trace/<cdb>_ora_12345_ep_A_bulk.trc`.

## 2. Format them with TKPROF (on the database server)

```bash
tkprof <path>_ep_A_bulk.trc      tkprof_A_bulk.txt      sys=no sort=prsela,exeela,fchela
tkprof <path>_ep_B_rowbyrow.trc  tkprof_B_rowbyrow.txt  sys=no sort=prsela,exeela,fchela
```

- `sys=no` hides Oracle's own recursive dictionary SQL, so only our statements are listed.
- `sort=…` puts the most expensive statements first.

If Oracle runs in Docker:

```bash
docker exec -it <container> bash -c "cd /opt/oracle/diag/rdbms/*/*/trace && ls -t *ep_*.trc | head"
docker exec -it <container> bash -c "cd /opt/oracle/diag/rdbms/*/*/trace && tkprof <file_A>.trc /tmp/tkprof_A_bulk.txt sys=no sort=prsela,exeela,fchela && tkprof <file_B>.trc /tmp/tkprof_B_rowbyrow.txt sys=no sort=prsela,exeela,fchela"
docker cp <container>:/tmp/tkprof_A_bulk.txt      trace/
docker cp <container>:/tmp/tkprof_B_rowbyrow.txt  trace/
```

Commit `trace/tkprof_A_bulk.txt` and `trace/tkprof_B_rowbyrow.txt`. The raw `.trc` files are not needed.

## 3. Compare (fill in from the two files)

For each file, read the **OVERALL TOTALS FOR ALL NON-RECURSIVE STATEMENTS** and **… RECURSIVE STATEMENTS** blocks at the end, and the block of the `UPDATE RESERVATION …` statement.

| | A: bulk (FORALL) | B: row by row |
|---|---|---|
| rows cancelled | 408 | 408 |
| UPDATE RESERVATION: parse count | 1 | 1 |
| UPDATE RESERVATION: execute count | **1** (one FORALL) | **408** |
| UPDATE RESERVATION: rows processed | 408 | 408 |
| SELECT … FROM RESERVATION (cursor): fetch count | 1 (BULK COLLECT LIMIT 1000) | 5 (batches of 100) |
| total parse count (recursive) | 870 | 1,644 |
| total execute count (recursive) | **2,589** | **4,901** |
| total elapsed seconds (recursive + top level) | 1.50 + 0.03 = **1.53** | 1.50 + 0.49 = **1.99** |
| total CPU seconds | 1.50 | 1.92 |
| `INSERT INTO AUDIT_LOG` execute count | 408 | 408 |

**What to look for:**

- **Execute counts.** A sends the UPDATE in batches of 1,000. B executes one UPDATE plus several SELECTs (status check, row lock, transition check, facility check) per reservation.
- **Fetch counts.** BULK COLLECT LIMIT 1000 fetches about rows ÷ 1,000 times; the cursor FOR loop fetches in batches of 100.
- **Parse counts.** These should be low in both, because PL/SQL caches its cursors: statements are parsed once and executed many times. A high parse count would show a missing bind variable.
- **Audit inserts.** Statement-level triggers fire once per statement execution. Check how many audit rows each transaction wrote; the script prints this at the end.

Measured on 11 Dec 2026 (Oracle AI Database 26ai Free, 23.26.4), each transaction in its own session, then rolled back. Files: `tkprof_A_bulk.txt`, `tkprof_B_rowbyrow.txt`.

**What the numbers show:** the UPDATE runs once in A and 408 times in B. B also runs a `SELECT … FOR UPDATE`, a transition check and two status lookups for every row, so it makes almost twice as many recursive calls (4,901 against 2,589) and takes about 30 % longer (1.99 s against 1.53 s). The audit cost is the same in both: the compound trigger fires for each FORALL element, so each transaction writes 408 audit rows.

**Conclusion to draw:** for the nightly expiry job, use the bulk version, because it needs fewer round trips between PL/SQL and SQL. Keep the row-by-row procedure for single decisions made by an officer, where the per-row checks (transition allowed, facility still free) are the point.
