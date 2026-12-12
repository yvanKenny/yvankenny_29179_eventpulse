# =====================================================================
# Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
# Group   : Tuesday (tue)           | Project    : EventPulse
# Phase VII - builds docs/presentation/tue_29179_Yvan_EventPulse_presentation.pptx
# Run     : powershell -File build_presentation.ps1 -Root <repo folder> -Work <temp folder> -OutPptx <file.pptx>
#           <temp folder> must contain bpmn.png (business_process_diagram.svg saved as PNG).
# The deck can also be edited directly in PowerPoint; this script only made the first version.
# =====================================================================
param([string]$Root, [string]$Work, [string]$OutPptx)
# Builds the Phase VII deck as raw OOXML (no PowerPoint/Node/Python here) + an HTML preview per slide.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$EMU = 914400
$G='1F4E3D'; $G2='2A5E4B'; $TINT='EEF4F0'; $GOLD='E3A21A'; $INK='1D2B24'; $MUTED='5F6F66'; $RED='B3261E'; $WH='FFFFFF'; $PALE='CFE3D6'; $LINE='C9D8CE'
$HEAD='Cambria'; $BODY='Calibri'; $MONO='Courier New'

function X([string]$s){ $s.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;').Replace('"','&quot;') }
function E([double]$in){ [int64][Math]::Round($in*$EMU) }

# ---------- slide model ----------
function P([string]$t, [double]$sz=16, [string]$c=$INK, [switch]$b, [switch]$bul, [string]$al='l', [string]$f='b', [double]$after=0, [switch]$i){
  @{t=$t; sz=$sz; c=$c; b=[bool]$b; bul=[bool]$bul; al=$al; f=$f; after=$after; i=[bool]$i} }
function T($x,$y,$w,$h,$paras,[string]$anchor='t',[double]$ins=0.08,[string]$fill=$null,[string]$name='Text'){
  @{k='text'; x=$x; y=$y; w=$w; h=$h; paras=@($paras); anchor=$anchor; ins=$ins; fill=$fill; name=$name} }
function Rect($x,$y,$w,$h,[string]$fill,[string]$line=$null,[switch]$round,[string]$name='Card'){
  @{k='rect'; x=$x; y=$y; w=$w; h=$h; fill=$fill; line=$line; round=[bool]$round; name=$name} }
function O($x,$y,$d,[string]$fill,[string]$txt,[double]$sz,[string]$c){
  @{k='oval'; x=$x; y=$y; w=$d; h=$d; fill=$fill; txt=$txt; sz=$sz; c=$c; name="Step $txt"} }
Add-Type -AssemblyName System.Drawing
# picture fitted inside the box x,y,w,h, keeping its real proportions (centred)
function I($x,$y,$w,$h,[string]$file,[string]$alt){
  $im=[Drawing.Image]::FromFile($file); $ar=$im.Width/$im.Height; $im.Dispose()
  if($w/$h -gt $ar){ $nw=$h*$ar; $x=$x+($w-$nw)/2; $w=$nw } else { $nh=$w/$ar; $h=$nh }
  @{k='img'; x=$x; y=$y; w=$w; h=$h; file=$file; alt=$alt; name='Picture'} }
function A($x1,$y1,$x2,$y2,[string]$c=$MUTED){ @{k='arrow'; x1=$x1; y1=$y1; x2=$x2; y2=$y2; c=$c; name='Arrow'} }

# split "**bold**" segments into runs
function Runs([string]$t){ $out=@(); $parts=[regex]::Split($t,'(\*\*[^*]+\*\*)'); foreach($p in $parts){ if($p -eq ''){continue}; if($p -match '^\*\*(.+)\*\*$'){ $out+=@{t=$Matches[1]; b=$true} } else { $out+=@{t=$p; b=$false} } }; $out }

$slides = New-Object Collections.Generic.List[object]
function NewSlide([string]$bg=$WH,[string]$title=$null,[int]$n=0){
  $s=@{bg=$bg; items=(New-Object Collections.Generic.List[object])}
  if($title){ $s.items.Add((T 0.6 0.38 12.1 0.8 @(P $title 32 $G -b -f 'h') 'ctr' 0.0 $null 'Title')) }
  if($n -gt 0){
    $s.items.Add((T 0.6 7.0 8 0.3 @(P 'EventPulse  |  Yvan Kenny RUHUMURIZA  |  29179  |  INSY 8311' 10 $MUTED) 't' 0.0 $null 'Footer'))
    $s.items.Add((T 10.7 7.0 2.0 0.3 @(P "$n / 10" 10 $MUTED -al 'r') 't' 0.0 $null 'Slide number')) }
  $slides.Add($s); $s }

$img = @{ erd = Join-Path $Root 'docs\design\erd.png'; pipe = Join-Path $Root 'docs\pipeline\data_pipeline.png'; bpmn = Join-Path $Work 'bpmn.png' }

# ===== 1 Title =====
$s = NewSlide $G
$s.items.Add((T 0.8 0.75 8.0 0.4 @(P 'INSY 8311  |  Database Development with PL/SQL  |  Final presentation' 14 $GOLD -b)))
$s.items.Add((T 0.8 1.25 8.0 1.1 @(P 'EventPulse' 60 $WH -b -f 'h') 't' 0.0))
$s.items.Add((T 0.8 2.5 7.6 1.4 @(P 'No more double-booked park venues: an Oracle PL/SQL booking system built on 94,487 real Chicago Park District permits' 22 $WH) 't' 0.0))
$s.items.Add((T 0.8 4.35 7.8 2.3 @(
  (P 'Yvan Kenny RUHUMURIZA  |  Student ID 29179  |  Tuesday group' 18 $WH -b -after 8),
  (P 'Instructor: Eric Maniraguha  |  AUCA, Faculty of Information Technology' 15 $PALE -after 4),
  (P 'PDB: tue_29179_yvan_eventpulse_db' 15 $PALE -after 4),
  (P 'GitHub: github.com/<your-username>/yvan_29179_eventPulse' 15 $GOLD)) 't' 0.0))
$s.items.Add((Rect 9.1 0.9 3.6 5.7 $G2 -round))
$y=1.15; foreach($st in @(@('94,487','permit rows loaded and cleaned'),@('1,923','park facilities in 351 parks'),@('87,385','reservations, each checked for clashes'))){
  $s.items.Add((T 9.35 $y 3.1 1.6 @((P $st[0] 40 $GOLD -b -f 'h'),(P $st[1] 15 $WH)) 't' 0.0)); $y+=1.8 }

# ===== 2 Problem =====
$s = NewSlide $WH 'The same park venue gets booked twice' 2
$s.items.Add((T 0.6 1.45 6.4 5.3 @(
  (P 'Who is affected' 20 $G -b -after 6),
  (P '**Event organizers:** a confirmed picnic, wedding or festival finds its grove already taken.' 16 -bul -after 6),
  (P '**Booking-desk clerks:** approvals are checked by hand against thousands of permits.' 16 -bul -after 6),
  (P '**Park managers:** no reliable view of how busy each facility is, and no record of who changed what.' 16 -bul -after 16),
  (P 'Why it matters' 20 $G -b -after 6),
  (P 'Every clash means a refund, a moved event and lost public trust. The rule is simple (one exclusive booking per facility per day), but nothing in the current data enforces it.' 16 -bul)) 't' 0.0))
$y=1.5; foreach($st in @(@('6,782','facility-days in the raw file booked by two different approved events'),@('5,471','approved exclusive reservations still overlapping another one after cleaning'),@('7,060','exact duplicate rows in the published file'))){
  $s.items.Add((Rect 7.4 $y 5.3 1.55 $TINT -round))
  $s.items.Add((T 7.6 $y 1.9 1.55 @(P $st[0] 36 $RED -b -f 'h') 'ctr' 0.0))
  $s.items.Add((T 9.55 $y 3.0 1.55 @(P $st[1] 15 $INK) 'ctr' 0.0)); $y+=1.75 }

# ===== 3 Solution =====
$s = NewSlide $WH 'EventPulse checks every booking inside the database' 3
$s.items.Add((Rect 0.6 1.4 12.1 0.85 $TINT -round))
$s.items.Add((T 0.85 1.4 11.6 0.85 @(P '**Main objective:** an Oracle PL/SQL database that accepts a park booking only when the facility is free and changes are allowed that day, and that audits every attempt.' 16) 'ctr' 0.0))
$steps=@(@('Request','A clerk calls pkg_ep_booking.book_event or prc_request_reservation, never a raw INSERT.'),
         @('Validate','fn_facility_is_free checks overlaps; the facility row is locked FOR UPDATE.'),
         @('Enforce','Triggers refuse changes Mon-Fri and on holidays; a compound trigger re-checks clashes.'),
         @('Audit','Every attempt goes to AUDIT_LOG as ALLOWED or DENIED, in an autonomous transaction.'))
for($k=0;$k -lt 4;$k++){ $x=0.6+$k*3.17
  $s.items.Add((Rect $x 2.55 2.6 2.25 $WH $LINE -round))
  $s.items.Add((O ($x+0.2) 2.72 0.5 $GOLD "$($k+1)" 16 $G))
  $s.items.Add((T ($x+0.82) 2.72 1.7 0.5 @(P $steps[$k][0] 18 $G -b) 'ctr' 0.0))
  $s.items.Add((T ($x+0.2) 3.32 2.25 1.45 @(P $steps[$k][1] 14) 't' 0.0))
  if($k -lt 3){ $s.items.Add((A ($x+2.62) 3.67 ($x+3.15) 3.67)) } }
$s.items.Add((T 0.6 5.0 12.1 1.9 @(
  (P 'Specific objectives' 17 $G -b -after 4),
  (P 'Load and clean the real permit file into 9 normalised (3NF) tables with named constraints.' 15 -bul -after 2),
  (P 'Block double booking and invalid status changes with PL/SQL functions, procedures and packages.' 15 -bul -after 2),
  (P 'Allow changes only on weekends that are not holidays, audit every attempt and give staff least-privilege roles.' 15 -bul -after 2),
  (P 'Show the data and the rules live through a web booking desk and dashboard.' 15 -bul)) 't' 0.0))

# ===== 4 Data / ERD =====
$s = NewSlide $WH 'Real data, normalised into 9 tables' 4
$s.items.Add((I 0.6 1.3 12.1 4.65 $img.erd 'Physical ERD: EVENT_CATEGORY, EVENT_TYPE, PARK, FACILITY, ORGANIZATION, REQUESTOR, PERMIT_STATUS, EVENT and RESERVATION with keys and delete rules'))
$facts=@(@('Source','Kaggle: Chicago Park District Event Permits (City of Chicago open data)'),@('Size','94,487 rows x 9 columns, permits from 2012 to 2020'),@('3NF','RESERVATION resolves the EVENT-FACILITY many-to-many link'),@('Privacy','Requestor names replaced by anonymous codes before loading'))
for($k=0;$k -lt 4;$k++){ $x=0.6+$k*3.1
  $s.items.Add((T $x 6.05 2.9 0.9 @((P $facts[$k][0] 14 $G -b),(P $facts[$k][1] 12 $MUTED)) 't' 0.0)) }

# ===== 5 Business process =====
$s = NewSlide $WH 'Business process: from request to decision' 5
$s.items.Add((I 0.6 1.3 12.1 3.67 $img.bpmn 'BPMN swimlane diagram: Event Organizer, EventPulse System, Attendee, Gate Staff and Manager lanes, with decisions Venue free, Enough stock, Seats left and Ticket valid'))
$cards=@(@('5 swimlanes','Organizer, EventPulse (Oracle), attendee, gate staff and manager / analyst.'),
         @('4 decisions','Venue free? is the one the data supports: fn_facility_is_free answers it in the database.'),
         @('Scope built','The real data covers permits and venue booking; tickets and gate check-in are future work.'))
for($k=0;$k -lt 3;$k++){ $x=0.6+$k*4.125
  $s.items.Add((Rect $x 5.2 3.85 1.6 $TINT -round))
  $s.items.Add((T ($x+0.2) 5.3 3.45 1.45 @((P $cards[$k][0] 17 $G -b -after 3),(P $cards[$k][1] 14)) 't' 0.0)) }

# ===== 6 PL/SQL =====
$s = NewSlide $WH 'PL/SQL: every feature has a job' 6
$feat=@(@('FUNCTION','fn_facility_is_free','Returns Y or N: does the period overlap an occupying booking? Used by every booking path and by the compound trigger.'),
        @('PROCEDURE','prc_request_reservation','Locks the facility (SELECT ... FOR UPDATE), checks the dates and inserts behind a SAVEPOINT. An OUT parameter returns the new id.'),
        @('PACKAGE','pkg_ep_booking.book_event','Registers an event and all its facilities, all or nothing: one clash rolls back to sp_book_event.'),
        @('CURSOR + BULK','expire_stale_requests','Explicit cursor, BULK COLLECT LIMIT 1000 and FORALL cancel stale tentative requests in batches.'),
        @('EXCEPTIONS','pkg_ep_const','Named exceptions with PRAGMA EXCEPTION_INIT and clear messages -20001 to -20009, e.g. facility busy.'),
        @('ANALYTICS','5 window-function reports','RANK, LAG, running SUM and NTILE answer business questions such as the busiest facilities and year-on-year demand.'))
for($k=0;$k -lt 6;$k++){ $x=0.6+($k%3)*4.125; $y=1.45+[Math]::Floor($k/3)*2.4
  $s.items.Add((Rect $x $y 3.85 2.15 $TINT -round))
  $s.items.Add((T ($x+0.2) ($y+0.15) 3.45 1.9 @((P $feat[$k][0] 12 $GOLD -b),(P $feat[$k][1] 17 $G -b -after 4),(P $feat[$k][2] 15)) 't' 0.0)) }
$s.items.Add((T 0.6 6.3 12.1 0.4 @(P '80 recorded tests (normal, edge, invalid, transaction) store expected vs actual results in TEST_LOG' 14 $G -i) 't' 0.0))

# ===== 7 Triggers and security =====
$s = NewSlide $WH 'Triggers and security: the rules cannot be skipped' 7
$s.items.Add((Rect 0.6 1.35 6.3 5.45 $TINT -round))
$s.items.Add((T 0.85 1.5 5.8 1.1 @((P 'The rule' 18 $G -b -after 2),(P 'No INSERT, UPDATE or DELETE from Monday to Friday, or on a public holiday in the coming month (HOLIDAYS table).' 15)) 't' 0.0))
$s.items.Add((T 0.85 2.7 5.8 1.25 @((P 'ORA-20100: INSERT on RESERVATION refused:' 12 $WH -f 'm'),(P 'Monday 2026-12-14 is a weekday. Changes are' 12 $WH -f 'm'),(P 'allowed only on Saturdays and Sundays that' 12 $WH -f 'm'),(P 'are not public holidays.' 12 $WH -f 'm')) 'ctr' 0.15 $INK 'Error message'))
$s.items.Add((T 0.85 4.1 5.8 2.6 @(
  (P '**9 statement triggers** call prc_check_dml_window on every protected table.' 14 -bul -after 4),
  (P '**Compound trigger** on RESERVATION: checks the day before the statement and clashes after it, with no ORA-04091 mutating-table error.' 14 -bul -after 4),
  (P '**AUDIT_LOG** gets a row for every attempt through an autonomous transaction, so denials are kept; the log is append-only.' 14 -bul)) 't' 0.0))
$sec=@(@('Least privilege','Viewer, clerk and manager roles. Staff have no table privileges, only EXECUTE on procedures.'),
       @('No SQL injection','Bind variables and a whitelisted sort: the text  x'' OR ''1''=''1'' --  finds 0 facilities.'),
       @('Password profile','5 failed logins lock the account for an hour; passwords expire after 90 days.'),
       @('Evidence','SQL Trace and TKPROF compare bulk and row-by-row; 7 audit queries report denials per user.'))
for($k=0;$k -lt 4;$k++){ $y=1.35+$k*1.4
  $s.items.Add((Rect 7.2 $y 5.5 1.25 $WH $LINE -round))
  $s.items.Add((T 7.4 ($y+0.08) 5.1 1.12 @((P $sec[$k][0] 16 $G -b -after 2),(P $sec[$k][1] 14)) 'ctr' 0.0)) }

# ===== 8 Innovation =====
$s = NewSlide $WH 'Innovation: a live booking desk on the real PDB' 8
$chain=@(@('Browser','Streamlit pages: dashboard, calendar, booking, approvals, audit'),
         @('python-oracledb','Thin mode, logs in as EP_CLERK01 or EP_MANAGER01, bind variables only'),
         @('PL/SQL','book_event, prc_change_status, prc_next_free_start, search'),
         @('Triggers','Weekday / holiday rule and the double-booking re-check'),
         @('Tables + audit','The 9 project tables and AUDIT_LOG in the PDB'))
for($k=0;$k -lt 5;$k++){ $x=0.6+$k*2.475; $fill= if($k -eq 0){$G}else{$TINT}; $tc= if($k -eq 0){$WH}else{$G}; $bc= if($k -eq 0){$WH}else{$INK}
  $s.items.Add((Rect $x 1.4 2.15 1.6 $fill -round))
  $s.items.Add((T ($x+0.12) 1.48 1.95 1.45 @((P $chain[$k][0] 16 $tc -b -after 2),(P $chain[$k][1] 14 $bc)) 't' 0.0))
  if($k -lt 4){ $s.items.Add((A ($x+2.17) 2.2 ($x+2.46) 2.2)) } }
$s.items.Add((T 0.6 3.3 6.4 3.5 @(
  (P 'Live demo' 18 $G -b -after 6),
  (P '**1  EP_VIEWER01:** dashboard and public calendar only; no booking pages.' 15 -after 5),
  (P '**2  EP_CLERK01** books two groves: refused on a weekday with ORA-20100. On a weekend it is saved, and a second booking of the same grove is refused.' 15 -after 5),
  (P '**3  Facility search** with  x'' OR ''1''=''1'' --  returns 0 rows.' 15 -after 5),
  (P '**4  EP_MANAGER01:** the denied attempt is in the audit monitor; approve a tentative request.' 15)) 't' 0.0))
$s.items.Add((Rect 7.3 3.3 5.4 2.85 $TINT -round))
$s.items.Add((T 7.5 3.42 5.0 2.7 @(
  (P 'Why this option' 18 $G -b -after 6),
  (P 'A user interface with a dashboard and security monitoring, built with Python Streamlit.' 15 -bul -after 5),
  (P 'Clerks and managers suffer from double booking, and they do not use SQL Developer.' 15 -bul -after 5),
  (P 'The app holds no business rules: refusing, locking and auditing happen in Oracle, so the app cannot bypass them.' 15 -bul)) 't' 0.0))

# ===== 9 Results / pipeline =====
$s = NewSlide $WH 'Results: from raw file to booking desk' 9
$s.items.Add((I 0.82 1.3 11.69 4.35 $img.pipe 'Data pipeline in 8 stages: data source, quality check and design, database, cleaning and loading, business logic, rules security and auditing, innovation, final results'))
$res=@(@('87,385','reservations loaded; every constraint validated'),@('80','recorded PL/SQL tests with expected vs actual'),@('11 of 17','audited attempts in the rule tests were denied'),@('0','table privileges held by staff accounts'))
for($k=0;$k -lt 4;$k++){ $x=0.6+$k*3.1
  $s.items.Add((T $x 5.8 2.9 1.1 @((P $res[$k][0] 28 $G -b -f 'h'),(P $res[$k][1] 12 $MUTED)) 't' 0.0)) }

# ===== 10 Conclusion =====
$s = NewSlide $G
$s.items.Add((T 0.8 0.55 11.7 0.8 @(P 'Conclusion' 36 $WH -b -f 'h') 'ctr' 0.0))
$cols=@(@('What works',@('Real permits in 9 3NF tables with named constraints.','Double booking refused in PL/SQL and again in a compound trigger.','A weekday / holiday rule with a complete audit trail.','A live web desk that uses the same rules.')),
        @('Challenges',@('A messy file: duplicates, "--" placeholders, dates stored as text, two fields packed in one.','The mutating-table error, solved with a compound trigger.','Testing a weekday rule on any day: an owner-only test clock.')),
        @('Future work',@('Tickets, payments and gate check-in from the Phase I process.','Scheduled alerts (DBMS_SCHEDULER) for stale requests.','A map of the busiest parks and an ORDS REST API for a mobile app.')))
for($k=0;$k -lt 3;$k++){ $x=0.8+$k*3.99
  $s.items.Add((Rect $x 1.6 3.75 3.6 $G2 -round))
  $ps=@(P $cols[$k][0] 20 $GOLD -b -after 8); foreach($b in $cols[$k][1]){ $ps+=(P $b 16 $WH -bul -after 6) }
  $s.items.Add((T ($x+0.22) 1.8 3.35 3.3 $ps 't' 0.0)) }
$s.items.Add((T 0.8 5.6 11.7 1.2 @((P 'Thank you. Questions?' 28 $WH -b -f 'h' -after 4),(P 'Yvan Kenny RUHUMURIZA  |  29179  |  EventPulse on tue_29179_yvan_eventpulse_db' 15 $PALE)) 't' 0.0))

# =====================================================================
# OOXML writer
# =====================================================================
$NS='xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"'
$GRP='<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
function Font([string]$f){ switch($f){ 'h'{$HEAD} 'm'{$MONO} default{$BODY} } }
function ParaXml($p){
  $algn = @{l='l'; ctr='ctr'; r='r'}[$p.al]
  $ppr = "<a:pPr algn=`"$algn`""
  if($p.bul){ $ppr += ' marL="228600" indent="-228600"' }
  $ppr += '>'
  if($p.after -gt 0){ $ppr += "<a:spcAft><a:spcPts val=`"$([int]($p.after*100))`"/></a:spcAft>" }
  if($p.bul){ $ppr += "<a:buClr><a:srgbClr val=`"$GOLD`"/></a:buClr><a:buFont typeface=`"Arial`"/><a:buChar char=`"&#8226;`"/>" } else { $ppr += '<a:buNone/>' }
  $ppr += '</a:pPr>'
  $rx=''; foreach($r in (Runs $p.t)){ $bb = $p.b -or $r.b
    $rx += "<a:r><a:rPr lang=`"en-US`" sz=`"$([int]($p.sz*100))`" b=`"$([int]$bb)`" i=`"$([int]$p.i)`" dirty=`"0`"><a:solidFill><a:srgbClr val=`"$($p.c)`"/></a:solidFill><a:latin typeface=`"$(Font $p.f)`"/><a:cs typeface=`"$(Font $p.f)`"/></a:rPr><a:t>$(X $r.t)</a:t></a:r>" }
  "<a:p>$ppr$rx<a:endParaRPr lang=`"en-US`" sz=`"$([int]($p.sz*100))`" dirty=`"0`"/></a:p>" }
function Xfrm($it){ "<a:xfrm><a:off x=`"$(E $it.x)`" y=`"$(E $it.y)`"/><a:ext cx=`"$(E $it.w)`" cy=`"$(E $it.h)`"/></a:xfrm>" }
function SlideXml($s, [ref]$rels){
  $id=2; $sb=New-Object Text.StringBuilder; $rid=2
  foreach($it in $s.items){
    $nm = X "$($it.name) $id"
    switch($it.k){
      'text' {
        $fill = if($it.fill){"<a:solidFill><a:srgbClr val=`"$($it.fill)`"/></a:solidFill>"}else{'<a:noFill/>'}
        $ins=E $it.ins; $anc=@{t='t'; ctr='ctr'; b='b'}[$it.anchor]
        $ps = ($it.paras | % { ParaXml $_ }) -join ''
        [void]$sb.Append("<p:sp><p:nvSpPr><p:cNvPr id=`"$id`" name=`"$nm`"/><p:cNvSpPr txBox=`"1`"/><p:nvPr/></p:nvSpPr><p:spPr>$(Xfrm $it)<a:prstGeom prst=`"rect`"><a:avLst/></a:prstGeom>$fill<a:ln><a:noFill/></a:ln></p:spPr><p:txBody><a:bodyPr wrap=`"square`" lIns=`"$ins`" tIns=`"$ins`" rIns=`"$ins`" bIns=`"$ins`" anchor=`"$anc`" rtlCol=`"0`"><a:noAutofit/></a:bodyPr><a:lstStyle/>$ps</p:txBody></p:sp>") }
      'rect' {
        $geom = if($it.round){'<a:prstGeom prst="roundRect"><a:avLst><a:gd name="adj" fmla="val 7000"/></a:avLst></a:prstGeom>'}else{'<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>'}
        $ln = if($it.line){"<a:ln w=`"12700`"><a:solidFill><a:srgbClr val=`"$($it.line)`"/></a:solidFill></a:ln>"}else{'<a:ln><a:noFill/></a:ln>'}
        [void]$sb.Append("<p:sp><p:nvSpPr><p:cNvPr id=`"$id`" name=`"$nm`"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr>$(Xfrm $it)$geom<a:solidFill><a:srgbClr val=`"$($it.fill)`"/></a:solidFill>$ln</p:spPr><p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang=`"en-US`"/></a:p></p:txBody></p:sp>") }
      'oval' {
        [void]$sb.Append("<p:sp><p:nvSpPr><p:cNvPr id=`"$id`" name=`"$nm`"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr>$(Xfrm $it)<a:prstGeom prst=`"ellipse`"><a:avLst/></a:prstGeom><a:solidFill><a:srgbClr val=`"$($it.fill)`"/></a:solidFill><a:ln><a:noFill/></a:ln></p:spPr><p:txBody><a:bodyPr lIns=`"0`" tIns=`"0`" rIns=`"0`" bIns=`"0`" anchor=`"ctr`"/><a:lstStyle/><a:p><a:pPr algn=`"ctr`"/><a:r><a:rPr lang=`"en-US`" sz=`"$([int]($it.sz*100))`" b=`"1`" dirty=`"0`"><a:solidFill><a:srgbClr val=`"$($it.c)`"/></a:solidFill><a:latin typeface=`"$HEAD`"/></a:rPr><a:t>$(X $it.txt)</a:t></a:r></a:p></p:txBody></p:sp>") }
      'img' {
        $r="rId$rid"; $rid++; $rels.Value += ,@($r, $it.file)
        [void]$sb.Append("<p:pic><p:nvPicPr><p:cNvPr id=`"$id`" name=`"$nm`" descr=`"$(X $it.alt)`"/><p:cNvPicPr><a:picLocks noChangeAspect=`"1`"/></p:cNvPicPr><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed=`"$r`"/><a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr>$(Xfrm $it)<a:prstGeom prst=`"rect`"><a:avLst/></a:prstGeom><a:ln w=`"9525`"><a:solidFill><a:srgbClr val=`"$LINE`"/></a:solidFill></a:ln></p:spPr></p:pic>") }
      'arrow' {
        $ax=@{x=$it.x1; y=$it.y1; w=[Math]::Max(0.0,$it.x2-$it.x1); h=[Math]::Max(0.0,$it.y2-$it.y1)}
        [void]$sb.Append("<p:cxnSp><p:nvCxnSpPr><p:cNvPr id=`"$id`" name=`"$nm`"/><p:cNvCxnSpPr/><p:nvPr/></p:nvCxnSpPr><p:spPr>$(Xfrm $ax)<a:prstGeom prst=`"straightConnector1`"><a:avLst/></a:prstGeom><a:ln w=`"28575`"><a:solidFill><a:srgbClr val=`"$($it.c)`"/></a:solidFill><a:tailEnd type=`"triangle`"/></a:ln></p:spPr></p:cxnSp>") }
    }
    $id++ }
  "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:sld $NS><p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val=`"$($s.bg)`"/></a:solidFill><a:effectLst/></p:bgPr></p:bg><p:spTree>$GRP$($sb.ToString())</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>" }

$theme = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?><a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="EventPulse"><a:themeElements><a:clrScheme name="EventPulse"><a:dk1><a:srgbClr val="$INK"/></a:dk1><a:lt1><a:srgbClr val="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="$G"/></a:dk2><a:lt2><a:srgbClr val="$TINT"/></a:lt2><a:accent1><a:srgbClr val="$G"/></a:accent1><a:accent2><a:srgbClr val="$GOLD"/></a:accent2><a:accent3><a:srgbClr val="$G2"/></a:accent3><a:accent4><a:srgbClr val="$RED"/></a:accent4><a:accent5><a:srgbClr val="$MUTED"/></a:accent5><a:accent6><a:srgbClr val="$PALE"/></a:accent6><a:hlink><a:srgbClr val="1F6FB2"/></a:hlink><a:folHlink><a:srgbClr val="6A1B9A"/></a:folHlink></a:clrScheme><a:fontScheme name="EventPulse"><a:majorFont><a:latin typeface="$HEAD"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont><a:minorFont><a:latin typeface="$BODY"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont></a:fontScheme><a:fmtScheme name="EventPulse"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="6350"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="12700"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="19050"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme></a:themeElements><a:objectDefaults/><a:extraClrSchemeLst/></a:theme>
"@
$master = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:sldMaster $NS><p:cSld><p:bg><p:bgRef idx=`"1001`"><a:schemeClr val=`"bg1`"/></p:bgRef></p:bg><p:spTree>$GRP</p:spTree></p:cSld><p:clrMap bg1=`"lt1`" tx1=`"dk1`" bg2=`"lt2`" tx2=`"dk2`" accent1=`"accent1`" accent2=`"accent2`" accent3=`"accent3`" accent4=`"accent4`" accent5=`"accent5`" accent6=`"accent6`" hlink=`"hlink`" folHlink=`"folHlink`"/><p:sldLayoutIdLst><p:sldLayoutId id=`"2147483649`" r:id=`"rId1`"/></p:sldLayoutIdLst><p:txStyles><p:titleStyle><a:lvl1pPr><a:defRPr sz=`"3600`"><a:latin typeface=`"+mj-lt`"/></a:defRPr></a:lvl1pPr></p:titleStyle><p:bodyStyle><a:lvl1pPr><a:defRPr sz=`"1600`"><a:latin typeface=`"+mn-lt`"/></a:defRPr></a:lvl1pPr></p:bodyStyle><p:otherStyle><a:lvl1pPr><a:defRPr sz=`"1600`"><a:latin typeface=`"+mn-lt`"/></a:defRPr></a:lvl1pPr></p:otherStyle></p:txStyles></p:sldMaster>"
$layout = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:sldLayout $NS type=`"blank`" preserve=`"1`"><p:cSld name=`"Blank`"><p:spTree>$GRP</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>"
$RELNS='http://schemas.openxmlformats.org/package/2006/relationships'; $RT='http://schemas.openxmlformats.org/officeDocument/2006/relationships'
function Rels($list){ "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships xmlns=`"$RELNS`">" + (($list | % { "<Relationship Id=`"$($_[0])`" Type=`"$RT/$($_[1])`" Target=`"$($_[2])`"/>" }) -join '') + '</Relationships>' }

$parts = [ordered]@{}; $media=@{}; $mediaN=0
$n=$slides.Count
$ct = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Types xmlns=`"http://schemas.openxmlformats.org/package/2006/content-types`"><Default Extension=`"rels`" ContentType=`"application/vnd.openxmlformats-package.relationships+xml`"/><Default Extension=`"xml`" ContentType=`"application/xml`"/><Default Extension=`"png`" ContentType=`"image/png`"/><Override PartName=`"/ppt/presentation.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml`"/><Override PartName=`"/ppt/slideMasters/slideMaster1.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml`"/><Override PartName=`"/ppt/slideLayouts/slideLayout1.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml`"/><Override PartName=`"/ppt/theme/theme1.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.theme+xml`"/><Override PartName=`"/ppt/presProps.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.presProps+xml`"/><Override PartName=`"/ppt/viewProps.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.viewProps+xml`"/><Override PartName=`"/ppt/tableStyles.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.tableStyles+xml`"/><Override PartName=`"/docProps/core.xml`" ContentType=`"application/vnd.openxmlformats-package.core-properties+xml`"/><Override PartName=`"/docProps/app.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.extended-properties+xml`"/>"
for($k=1;$k -le $n;$k++){ $ct += "<Override PartName=`"/ppt/slides/slide$k.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.slide+xml`"/>" }
$ct += '</Types>'
$parts['[Content_Types].xml']=$ct
$parts['_rels/.rels'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships xmlns=`"$RELNS`"><Relationship Id=`"rId1`" Type=`"$RT/officeDocument`" Target=`"ppt/presentation.xml`"/><Relationship Id=`"rId2`" Type=`"http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties`" Target=`"docProps/core.xml`"/><Relationship Id=`"rId3`" Type=`"$RT/extended-properties`" Target=`"docProps/app.xml`"/></Relationships>"
$now=(Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$parts['docProps/core.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><cp:coreProperties xmlns:cp=`"http://schemas.openxmlformats.org/package/2006/metadata/core-properties`" xmlns:dc=`"http://purl.org/dc/elements/1.1/`" xmlns:dcterms=`"http://purl.org/dc/terms/`" xmlns:xsi=`"http://www.w3.org/2001/XMLSchema-instance`"><dc:title>EventPulse - final presentation</dc:title><dc:creator>Yvan Kenny RUHUMURIZA</dc:creator><dcterms:created xsi:type=`"dcterms:W3CDTF`">$now</dcterms:created><dcterms:modified xsi:type=`"dcterms:W3CDTF`">$now</dcterms:modified></cp:coreProperties>"
$parts['docProps/app.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Properties xmlns=`"http://schemas.openxmlformats.org/officeDocument/2006/extended-properties`"><Application>Microsoft Office PowerPoint</Application><Slides>$n</Slides></Properties>"
$sldIds = (1..$n | % { "<p:sldId id=`"$(255+$_)`" r:id=`"rId$($_+1)`"/>" }) -join ''
$parts['ppt/presentation.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:presentation $NS saveSubsetFonts=`"1`"><p:sldMasterIdLst><p:sldMasterId id=`"2147483648`" r:id=`"rId1`"/></p:sldMasterIdLst><p:sldIdLst>$sldIds</p:sldIdLst><p:sldSz cx=`"12192000`" cy=`"6858000`"/><p:notesSz cx=`"6858000`" cy=`"9144000`"/></p:presentation>"
$pr=@(,@('rId1','slideMaster','slideMasters/slideMaster1.xml')); for($k=1;$k -le $n;$k++){ $pr += ,@("rId$($k+1)",'slide',"slides/slide$k.xml") }
$pr += ,@("rId$($n+2)",'presProps','presProps.xml'); $pr += ,@("rId$($n+3)",'viewProps','viewProps.xml'); $pr += ,@("rId$($n+4)",'theme','theme/theme1.xml'); $pr += ,@("rId$($n+5)",'tableStyles','tableStyles.xml')
$parts['ppt/_rels/presentation.xml.rels'] = Rels $pr
$parts['ppt/presProps.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:presentationPr $NS/>"
$parts['ppt/viewProps.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><p:viewPr $NS><p:normalViewPr><p:restoredLeft sz=`"15620`"/><p:restoredTop sz=`"94660`"/></p:normalViewPr><p:gridSpacing cx=`"76200`" cy=`"76200`"/></p:viewPr>"
$parts['ppt/tableStyles.xml'] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><a:tblStyleLst xmlns:a=`"http://schemas.openxmlformats.org/drawingml/2006/main`" def=`"{5C22544A-7EE6-4342-B048-85BDC9FD1C3A}`"/>"
$parts['ppt/theme/theme1.xml'] = $theme.Trim()
$parts['ppt/slideMasters/slideMaster1.xml'] = $master
$parts['ppt/slideMasters/_rels/slideMaster1.xml.rels'] = Rels @(@('rId1','slideLayout','../slideLayouts/slideLayout1.xml'),@('rId2','theme','../theme/theme1.xml'))
$parts['ppt/slideLayouts/slideLayout1.xml'] = $layout
$parts['ppt/slideLayouts/_rels/slideLayout1.xml.rels'] = Rels @(,@('rId1','slideMaster','../slideMasters/slideMaster1.xml'))
for($k=1;$k -le $n;$k++){
  $rels=@(); $xml = SlideXml $slides[$k-1] ([ref]$rels)
  $parts["ppt/slides/slide$k.xml"] = $xml
  $rl=@(,@('rId1','slideLayout','../slideLayouts/slideLayout1.xml'))
  foreach($r in $rels){ if(-not $media.ContainsKey($r[1])){ $mediaN++; $media[$r[1]]="image$mediaN.png" }; $rl += ,@($r[0],'image',"../media/$($media[$r[1]])") }
  $parts["ppt/slides/_rels/slide$k.xml.rels"] = Rels $rl }

# check every XML part parses
foreach($kv in $parts.GetEnumerator()){ try { [xml]$kv.Value | Out-Null } catch { throw "Bad XML in $($kv.Key): $_" } }

if(Test-Path $OutPptx){ Remove-Item $OutPptx -Force }
$fs=[IO.File]::Open($OutPptx,'CreateNew'); $zip=New-Object IO.Compression.ZipArchive($fs,[IO.Compression.ZipArchiveMode]::Create)
$utf8=New-Object Text.UTF8Encoding $false
foreach($kv in $parts.GetEnumerator()){ $e=$zip.CreateEntry($kv.Key,[IO.Compression.CompressionLevel]::Optimal); $w=New-Object IO.StreamWriter($e.Open(),$utf8); $w.Write($kv.Value); $w.Close() }
foreach($kv in $media.GetEnumerator()){ $e=$zip.CreateEntry("ppt/media/$($kv.Value)"); $st=$e.Open(); $b=[IO.File]::ReadAllBytes($kv.Key); $st.Write($b,0,$b.Length); $st.Close() }
$zip.Dispose(); $fs.Dispose()

# =====================================================================
# HTML preview (same model, 96 px per inch)
# =====================================================================
function Px([double]$v){ [Math]::Round($v*96,2) }
for($k=1;$k -le $n;$k++){ $s=$slides[$k-1]
  $h=New-Object Text.StringBuilder
  [void]$h.Append("<html><head><meta charset='utf-8'><style>body{margin:0}#s{position:relative;width:1280px;height:720px;overflow:hidden;background:#$($s.bg)}div.b{position:absolute;box-sizing:border-box;overflow:visible}p{margin:0;line-height:1.2;white-space:pre-wrap}p.bul{padding-left:24px;text-indent:-24px}p.bul:before{content:'\2022';color:#$GOLD;display:inline-block;width:24px;text-indent:0;font-family:Arial}</style></head><body><div id='s'>")
  foreach($it in $s.items){
    $pos="left:$(Px $it.x)px;top:$(Px $it.y)px;width:$(Px $it.w)px;height:$(Px $it.h)px"
    switch($it.k){
      'rect' { $rad= if($it.round){"border-radius:$(Px ([Math]::Min($it.w,$it.h)*0.07))px"}else{''}; $bd= if($it.line){"border:1px solid #$($it.line)"}else{''}; [void]$h.Append("<div class='b' style='$pos;background:#$($it.fill);$rad;$bd'></div>") }
      'oval' { [void]$h.Append("<div class='b' style='$pos;background:#$($it.fill);border-radius:50%;display:flex;align-items:center;justify-content:center;font:bold $($it.sz)pt $HEAD;color:#$($it.c)'>$(X $it.txt)</div>") }
      'img'  { [void]$h.Append("<img style='position:absolute;$pos;border:1px solid #$LINE;box-sizing:border-box' src='file:///$($it.file.Replace('\','/'))'>") }
      'arrow'{ [void]$h.Append("<svg style='position:absolute;left:0;top:0' width='1280' height='720'><defs><marker id='m$k' markerWidth='8' markerHeight='8' refX='6' refY='4' orient='auto'><path d='M0,0 L8,4 L0,8 z' fill='#$($it.c)'/></marker></defs><line x1='$(Px $it.x1)' y1='$(Px $it.y1)' x2='$(Px $it.x2)' y2='$(Px $it.y2)' stroke='#$($it.c)' stroke-width='3' marker-end='url(#m$k)'/></svg>") }
      'text' {
        $jc=@{t='flex-start'; ctr='center'; b='flex-end'}[$it.anchor]; $bg= if($it.fill){"background:#$($it.fill)"}else{''}
        [void]$h.Append("<div class='b' style='$pos;$bg;padding:$(Px $it.ins)px;display:flex;flex-direction:column;justify-content:$jc;outline:1px dashed rgba(255,0,0,.0)'>")
        foreach($p in $it.paras){ $al=@{l='left'; ctr='center'; r='right'}[$p.al]; $cls= if($p.bul){'bul'}else{''}
          $inner = ((Runs $p.t) | % { $bb=$p.b -or $_.b; "<span style='font-weight:$(if($bb){700}else{400})'>$(X $_.t)</span>" }) -join ''
          [void]$h.Append("<p class='$cls' style='font-family:$(Font $p.f);font-size:$($p.sz)pt;color:#$($p.c);text-align:$al;margin-bottom:$($p.after)pt;font-style:$(if($p.i){'italic'}else{'normal'})'>$inner</p>") }
        [void]$h.Append('</div>') }
    } }
  [void]$h.Append('</div></body></html>')
  [IO.File]::WriteAllText((Join-Path $Work "slide$k.html"),$h.ToString(),$utf8) }
"slides=$n media=$($media.Count) size=$((Get-Item $OutPptx).Length)"
