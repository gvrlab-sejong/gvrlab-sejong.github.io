# Regenerates publications.md (and the stat counters in index.md) from
# Prof. Soo-Mi Choi's homepage. Run from the repository root:
#   pwsh ./.github/scripts/update-publications.ps1
# Works on Windows PowerShell 5.1 and PowerShell 7 (GitHub Actions).
# Fails (exit 1) without writing anything if the result looks wrong.

param(
  [string]$PubUrl = 'https://prof.sejong.ac.kr/smchoi/html/publications.do',
  [string]$PatUrl = 'https://prof.sejong.ac.kr/smchoi/html/patentsswtalks.do',
  [string]$PubFile = 'publications.md',
  [string]$IndexFile = 'index.md'
)
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Category per section heading on the source pages: key, label, badge
$cats = [ordered]@{
  'International Journals (SCI, SCIE, SSCI)' = @('sci', 'SCI(E) Journals', 'SCI')
  'International Conferences'               = @('intconf', 'International Conferences', 'Int&#39;l Conf')
  'Domestic Journals'                       = @('domj', 'Domestic Journals', 'Domestic J')
  'Domestic Conferences (2003~)'            = @('domc', 'Domestic Conferences', 'Domestic C')
  'International Patents'                   = @('intpat', 'International Patents', 'Int&#39;l Patent')
  'Domestic Patents'                        = @('dompat', 'Domestic Patents', 'Patent')
  'Software Registration'                   = @('sw', 'Software', 'SW')
  'Books/ Book Chapter'                     = @('book', 'Books', 'Book')
  'Invited Talks'                           = @('talk', 'Invited Talks', 'Talk')
}
$catOrder = @($cats.Values | ForEach-Object { $_[0] })

function Get-Page([string]$url) {
  $tmp = [System.IO.Path]::GetTempFileName()
  try {
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing -TimeoutSec 60
    return [System.IO.File]::ReadAllText($tmp, [System.Text.Encoding]::UTF8)
  } finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}

# Plain text of a cell/paragraph; keeps underline (= professor's name) and links as markers
function Convert-Cell([string]$s) {
  $s = $s -replace '(?is)<br\s*/?>', ' '
  $s = $s -replace '(?is)<u>\s*', '[[U]]' -replace '(?is)\s*</u>', '[[/U]]'
  $s = $s -replace '(?is)<a [^>]*href="([^"]+)"[^>]*>', '[[A:$1]]' -replace '(?is)</a>', '[[/A]]'
  $s = $s -replace '(?s)<[^>]+>', ''
  $s = [System.Net.WebUtility]::HtmlDecode($s)
  $s = $s -replace '[\s\u00a0]+', ' '
  return $s.Trim()
}

# Page -> list of "TXT heading" / "ROW cell || cell" lines from the CMS content area
function Get-Rows([string]$html) {
  $start = $html.IndexOf('id="cms-content"')
  if ($start -lt 0) { throw 'cms-content not found: page layout changed?' }
  $end = $html.IndexOf('<footer', $start)
  if ($end -lt 0) { $end = $html.Length }
  $c = $html.Substring($start, $end - $start)
  $out = New-Object System.Collections.ArrayList
  foreach ($m in [regex]::Matches($c, '(?is)<table.*?</table>|<(p|h[1-6]|div)\b[^>]*>.*?</\1>')) {
    if ($m.Value -match '^(?is)<table') {
      foreach ($tr in [regex]::Matches($m.Value, '(?is)<tr\b.*?</tr>')) {
        $cells = @()
        foreach ($td in [regex]::Matches($tr.Value, '(?is)<t[dh]\b[^>]*>(.*?)</t[dh]>')) { $cells += (Convert-Cell $td.Groups[1].Value) }
        [void]$out.Add('ROW ' + ($cells -join ' || '))
      }
    } else {
      $x = Convert-Cell $m.Value
      if ($x) { [void]$out.Add('TXT ' + $x) }
    }
  }
  return $out
}

function Format-Entry([string]$s) {
  $s = [System.Net.WebUtility]::HtmlEncode($s)
  $s = $s -replace '\[\[/U\]\]\[\[U\]\]', ''
  $s = $s -replace '\[\[U\]\]', '<strong>' -replace '\[\[/U\]\]', '</strong>'
  $s = $s -replace '\[\[A:([^\]]+)\]\]', '<a href="$1" target="_blank" rel="noopener">' -replace '\[\[/A\]\]', '</a>'
  return $s.Trim()
}

# ---------- Collect entries ----------
$items = New-Object System.Collections.ArrayList
foreach ($url in @($PubUrl, $PatUrl)) {
  $cur = $null
  foreach ($l in (Get-Rows (Get-Page $url))) {
    if ($l.StartsWith('TXT ')) {
      $h = $l.Substring(4).Trim()
      if ($cats.Contains($h)) { $cur = $cats[$h] } else { $cur = $null; Write-Host "Ignoring heading: $h" }
    } elseif ($l -match '^ROW (\d+) \|\| (.*)$') {
      if ($null -eq $cur) { throw "Entry outside a known section: $l" }
      $text = $Matches[2]; $n = [int]$Matches[1]
      $yt = $text -replace '\(early online[^)]*\)', ''
      $ym = [regex]::Matches($yt, '(?<![\d-])((?:19|20)\d{2})\s?[\.-]\s?\d')
      if ($ym.Count -eq 0) { $ym = [regex]::Matches($yt, '(?<![\d-])((?:19|20)\d{2})(?!\d)') }
      if ($ym.Count -eq 0) { throw "No year found: $l" }
      $y = [int]$ym[$ym.Count - 1].Groups[1].Value
      [void]$items.Add([pscustomobject]@{ Cat = $cur[0]; Label = $cur[1]; Short = $cur[2]; N = $n; Text = $text; Year = $y; Idx = $items.Count })
    }
  }
}

# ---------- Sanity checks against the current page ----------
$old = @{}
if (Test-Path $PubFile) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($PubFile, $utf8), 'class="pub-item" data-cat="(\w+)"')) {
    $k = $m.Groups[1].Value; if ($old.ContainsKey($k)) { $old[$k]++ } else { $old[$k] = 1 }
  }
}
$problems = @()
foreach ($k in $catOrder) {
  $new = @($items | Where-Object Cat -eq $k).Count
  $prev = if ($old.ContainsKey($k)) { $old[$k] } else { 0 }
  Write-Host ("{0,-8} {1,4} (was {2})" -f $k, $new, $prev)
  if ($new -lt $prev) { $problems += "$k dropped from $prev to $new" }
}
if ($problems.Count -gt 0) {
  Write-Host ('::error::Not updating, entries would disappear: ' + ($problems -join '; '))
  exit 1
}

# ---------- Build publications.md ----------
$sb = New-Object System.Text.StringBuilder
function W([string]$s) { [void]$sb.Append($s + "`n") }

W '---'
W 'layout: default'
W 'title: Publications'
W 'permalink: /publications/'
W '---'
W ''
W '# Publications'
W ''

$years = $items | Group-Object Year | Sort-Object { [int]$_.Name } -Descending

W '<div class="pub-controls" id="pub-controls">'
W '  <input type="search" id="pub-search" class="pub-search" placeholder="Search by title, author, venue, keyword&hellip;" aria-label="Search publications">'
W '  <div class="chip-row" id="cat-chips" role="group" aria-label="Category">'
W ('    <button type="button" class="chip active" data-cat="all">All <span class="count">' + $items.Count + '</span></button>')
foreach ($v in $cats.Values) {
  $c = @($items | Where-Object Cat -eq $v[0]).Count
  W ('    <button type="button" class="chip" data-cat="' + $v[0] + '">' + $v[1] + ' <span class="count">' + $c + '</span></button>')
}
W '  </div>'
W '  <div class="chip-row" id="year-chips" role="group" aria-label="Year">'
W '    <button type="button" class="chip active" data-year="all">All years</button>'
foreach ($g in $years) { if ([int]$g.Name -ge 2018) { W ('    <button type="button" class="chip" data-year="' + $g.Name + '">' + $g.Name + '</button>') } }
W '    <button type="button" class="chip" data-year="earlier" data-max="2017">~2017</button>'
W '  </div>'
W '  <p class="pub-status" id="pub-status" aria-live="polite"></p>'
W '</div>'
W ''
W '<p class="pub-note"><strong>Bold</strong>: Prof. Soo-Mi Choi &middot; * Corresponding author</p>'
W ''

foreach ($g in $years) {
  W ('<section class="year-sec" id="y' + $g.Name + '" data-year="' + $g.Name + '">')
  W ('  <h2 class="year-title">' + $g.Name + ' <span class="year-count">' + $g.Count + '</span></h2>')
  foreach ($ck in $catOrder) {
    $list = @($g.Group | Where-Object Cat -eq $ck | Sort-Object Idx)
    if ($list.Count -eq 0) { continue }
    W ('  <div class="cat-block" data-cat="' + $ck + '">')
    W ('    <h3 class="cat-title">' + $list[0].Label + '</h3>')
    W '    <ul class="pub-list">'
    foreach ($it in $list) {
      W ('      <li class="pub-item" data-cat="' + $ck + '"><span class="badge b-' + $ck + '">' + $it.Short + '</span><span class="pub-text">' + (Format-Entry $it.Text) + '</span></li>')
    }
    W '    </ul>'
    W '  </div>'
  }
  W '</section>'
}
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $PubFile), $sb.ToString(), $utf8)

# ---------- Update the counters on the About page ----------
if (Test-Path $IndexFile) {
  $idx = [System.IO.File]::ReadAllText((Join-Path (Get-Location) $IndexFile), $utf8)
  $counts = @{
    'SCI(E) Journal Papers'          = @($items | Where-Object Cat -eq 'sci').Count
    'International Conference Papers' = @($items | Where-Object Cat -eq 'intconf').Count
    'Patents'                        = @($items | Where-Object { $_.Cat -eq 'intpat' -or $_.Cat -eq 'dompat' }).Count
  }
  foreach ($label in $counts.Keys) {
    $n = $counts[$label]
    $idx = [regex]::Replace($idx, 'data-count="\d+">\d+(</span><span class="label">' + [regex]::Escape($label) + '<)', ('data-count="' + $n + '">' + $n + '$1'))
  }
  [System.IO.File]::WriteAllText((Join-Path (Get-Location) $IndexFile), $idx, $utf8)
}
Write-Host ("Done: {0} entries in {1} years" -f $items.Count, @($years).Count)
