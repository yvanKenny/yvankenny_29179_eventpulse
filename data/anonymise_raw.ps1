# =====================================================================
# Student : Yvan Kenny RUHUMURIZA   | Student ID : 29179
# Group   : Tuesday (tue)           | Project    : EventPulse
# Phase II - one-time anonymisation of the downloaded raw file
# =====================================================================
# Input : the original Kaggle download (kept OUTSIDE the repository)
# Output: data/raw/chicago_park_event_permits_raw.csv  (never edited after)
#
# What is changed, and nothing else:
#   1. Requestor (a private person, often "First Last Company") is
#      replaced by a stable code REQ-00001, REQ-00002 ... numbered by
#      first appearance in the file. The system accounts
#      "Permit Holder Account", "Place Holder Account" and "--" are kept.
#      The code -> name mapping is NOT saved anywhere.
#   2. Event Description of private events (Venue Rental - Wedding,
#      Venue Rental - Social, Permit - Picnic Level 1-4, all Commemorative
#      permits, and any description mentioning a wedding, birthday, family,
#      reunion, memorial, funeral and similar) is replaced by a generic
#      label, keeping the permit order number (#nnnnn) if present, because
#      these descriptions name families and couples.
#   3. In all other descriptions the requestor's own first and last name
#      are replaced by [name] (best effort).
# Row order, columns, dates, parks, facilities, organizations, event
# types and statuses are untouched, so data quality issues are preserved.
# Usage: powershell -File data\anonymise_raw.ps1 -Source <original.csv>
# =====================================================================
param(
  [Parameter(Mandatory=$true)][string]$Source,
  [string]$Target = (Join-Path $PSScriptRoot 'raw\chicago_park_event_permits_raw.csv')
)
Add-Type -AssemblyName Microsoft.VisualBasic

function Format-CsvField([string]$v){
  if($v -match '[",\r\n]'){ return '"' + $v.Replace('"','""') + '"' } else { return $v }
}

$system  = @('Permit Holder Account','Place Holder Account','--')
$private = @{ 'Venue Rental - Wedding'='Private wedding'; 'Venue Rental - Social'='Private social event';
              'Permit - Picnic Level 1'='Private picnic'; 'Permit - Picnic Level 2'='Private picnic';
              'Permit - Picnic Level 3'='Private picnic'; 'Permit - Picnic Level 4'='Private picnic' }
# descriptions of family occasions name private people whatever the event type
$privateWords = '(?i)\b(wedding|bridal|birthday|b-day|bday|family|reunion|memorial|funeral|celebration of life|baby shower|anniversary|quincea|graduation party|engagement|vow renewal|christening|baptism)\b'
$codes = @{}; $next = 0; $rows = 0; $descChanged = 0

$p = New-Object Microsoft.VisualBasic.FileIO.TextFieldParser($Source)
$p.TextFieldType = 'Delimited'; $p.SetDelimiters(','); $p.HasFieldsEnclosedInQuotes = $true
$w = New-Object IO.StreamWriter($Target, $false, (New-Object Text.UTF8Encoding $false))
$header = $p.ReadFields(); $w.WriteLine(($header | % { Format-CsvField $_ }) -join ',')

while(-not $p.EndOfData){
  $f = $p.ReadFields(); $rows++
  $req = $f[0]; $type = $f[6]; $desc = $f[7]; $orig = $desc
  if($system -notcontains $req){
    if(-not $codes.ContainsKey($req)){ $next++; $codes[$req] = 'REQ-{0:D5}' -f $next }
    $label = $null
    if($private.ContainsKey($type)){ $label = $private[$type] }
    elseif($type -like '*Commemorative*'){ $label = 'Private commemorative event' }
    elseif($orig -match $privateWords){ $label = 'Private family event' }
    if($label){
      $desc = $label; if($orig -match '#\d+'){ $desc += ' ' + $matches[0] }
    } else {
      $tok = @($req -split '\s+' | ? { $_ -match '^[A-Za-z][A-Za-z''\-]{2,}$' } | Select-Object -First 2)
      foreach($t in $tok){ $desc = [regex]::Replace($desc, '\b' + [regex]::Escape($t) + '(''s)?\b', '[name]', 'IgnoreCase') }
    }
    $f[0] = $codes[$req]
  }
  if($desc -ne $orig){ $descChanged++ }
  $f[7] = $desc
  $w.WriteLine(($f | % { Format-CsvField $_ }) -join ',')
}
$p.Close(); $w.Close()
"rows written: $rows | requestors pseudonymised: $($codes.Count) | descriptions changed: $descChanged"
