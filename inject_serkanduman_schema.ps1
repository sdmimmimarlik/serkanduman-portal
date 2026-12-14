<#
  inject_serkanduman_schema.ps1
  serkanduman.com sdmimproje.html ve sdmimproje/*.html arşiv sayfalarına
  idempotent olarak Article/CollectionPage + BreadcrumbList + Person (@id) JSON-LD enjekte eder.
  Tescilli makale metinlerine dokunmaz; yalnız <head> içine yapılandırılmış veri ekler.
#>
$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$root = 'C:\Users\CASPER\Desktop\serkanduman-portal'

function Decode-Html([string]$s) {
    if ([string]::IsNullOrWhiteSpace($s)) { return '' }
    return [System.Net.WebUtility]::HtmlDecode(($s -replace '\s+', ' ').Trim())
}

function Inject-SchemaBlock([string]$html, [string]$jsonLd) {
    $block = "<!-- SD-SCHEMA-START -->`n  <script type=`"application/ld+json`">`n$jsonLd`n  </script>`n  <!-- SD-SCHEMA-END -->"
    if ($html -match '(?s)<!-- SD-SCHEMA-START -->.*?<!-- SD-SCHEMA-END -->') {
        return [regex]::Replace($html, '(?s)<!-- SD-SCHEMA-START -->.*?<!-- SD-SCHEMA-END -->', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $block })
    }
    return [regex]::Replace($html, '(?i)</head>', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) "  $block`n</head>" }, 1)
}

$updatedFiles = New-Object System.Collections.Generic.List[string]
$errors = 0

# 1) sdmimproje.html (CollectionPage + BreadcrumbList)
$archiveIndex = Join-Path $root 'sdmimproje.html'
if (Test-Path $archiveIndex) {
    $html = [System.IO.File]::ReadAllText($archiveIndex, $utf8NoBom)
    $colSchema = [ordered]@{
        '@context' = 'https://schema.org'
        '@graph'   = @(
            [ordered]@{
                '@type'       = 'CollectionPage'
                '@id'         = 'https://serkanduman.com/sdmimproje#collection'
                'url'         = 'https://serkanduman.com/sdmimproje'
                'name'        = 'SDMİM PROJE Müze Arşivi (2012–2023) | Dr. Mimar Serkan Duman'
                'description' = "Dr. Mimar Serkan Duman'ın 2012–2023 yılları arasında yayın yapan mimarlık, şehircilik ve tefekkür külliyatı müze arşivi."
                'inLanguage'  = 'tr'
                'author'      = [ordered]@{
                    '@type' = 'Person'
                    '@id'   = 'https://serkanduman.com/#person'
                    'name'  = 'Dr. Mimar Serkan Duman'
                    'url'   = 'https://serkanduman.com/'
                }
                'publisher'   = [ordered]@{ '@id' = 'https://serkanduman.com/#person' }
                'isPartOf'    = [ordered]@{ '@id' = 'https://serkanduman.com/#website' }
            },
            [ordered]@{
                '@type'           = 'BreadcrumbList'
                'itemListElement' = @(
                    [ordered]@{ '@type' = 'ListItem'; 'position' = 1; 'name' = 'Ana Sayfa'; 'item' = 'https://serkanduman.com/' },
                    [ordered]@{ '@type' = 'ListItem'; 'position' = 2; 'name' = 'SDMİM PROJE Müze Arşivi'; 'item' = 'https://serkanduman.com/sdmimproje' }
                )
            }
        )
    }
    $json = $colSchema | ConvertTo-Json -Depth 10 -Compress
    $null = $json | ConvertFrom-Json
    $newHtml = Inject-SchemaBlock $html $json
    if ($newHtml -ne $html) {
        [System.IO.File]::WriteAllText($archiveIndex, $newHtml, $utf8NoBom)
        $updatedFiles.Add('sdmimproje.html')
    }
}

# 2) sdmimproje/*.html (247 arşiv makalesi)
$archiveDir = Join-Path $root 'sdmimproje'
$files = Get-ChildItem $archiveDir -Filter '*.html'
foreach ($f in $files) {
    $html = [System.IO.File]::ReadAllText($f.FullName, $utf8NoBom)
    if ($html -match 'http-equiv="refresh"') { continue }

    $h1Match = [regex]::Match($html, '(?is)<h1[^>]*>(.*?)</h1>')
    $titleMatch = [regex]::Match($html, '(?is)<title>(.*?)</title>')
    $headline = if ($h1Match.Success) { Decode-Html ($h1Match.Groups[1].Value -replace '<[^>]+>', '') }
                elseif ($titleMatch.Success) { Decode-Html (($titleMatch.Groups[1].Value -split '\|')[0]) }
                else { $f.BaseName }

    $descMatch = [regex]::Match($html, '(?is)<meta\s+name="description"\s+content="([^"]*)"')
    $desc = if ($descMatch.Success) { Decode-Html $descMatch.Groups[1].Value } else { "$headline — Dr. Mimar Serkan Duman SDMİM PROJE Müze Arşivi." }

    $canonMatch = [regex]::Match($html, '(?is)<link\s+rel="canonical"\s+href="([^"]*)"')
    $url = if ($canonMatch.Success) { $canonMatch.Groups[1].Value.Trim() } else { "https://serkanduman.com/sdmimproje/$($f.BaseName)" }

    $dateIso = $null
    $dateMatch = [regex]::Match($html, 'İlk Neşir Tarihi:\s*<strong[^>]*>\s*(\d{2})/(\d{2})/(\d{4})\s*</strong>')
    if ($dateMatch.Success) {
        $dateIso = "$($dateMatch.Groups[3].Value)-$($dateMatch.Groups[2].Value)-$($dateMatch.Groups[1].Value)"
    }

    $tagMatches = [regex]::Matches($html, 'href=''/sdmimproje\.html\?tag=[^'']+''[^>]*>#([^<]+)</a>')
    $keywords = @()
    foreach ($tm in $tagMatches) {
        $kw = Decode-Html $tm.Groups[1].Value
        if ($kw -and ($keywords -notcontains $kw)) { $keywords += $kw }
    }

    $article = [ordered]@{
        '@type'            = 'Article'
        '@id'              = "$url#article"
        'mainEntityOfPage' = [ordered]@{ '@type' = 'WebPage'; '@id' = $url }
        'headline'         = $headline
        'description'      = $desc
        'url'              = $url
        'inLanguage'       = 'tr'
        'author'           = [ordered]@{
            '@type' = 'Person'
            '@id'   = 'https://serkanduman.com/#person'
            'name'  = 'Dr. Mimar Serkan Duman'
            'url'   = 'https://serkanduman.com/'
        }
        'publisher'        = [ordered]@{
            '@type' = 'Person'
            '@id'   = 'https://serkanduman.com/#person'
            'name'  = 'Dr. Mimar Serkan Duman'
            'url'   = 'https://serkanduman.com/'
        }
        'isPartOf'         = [ordered]@{
            '@type' = 'CollectionPage'
            '@id'   = 'https://serkanduman.com/sdmimproje#collection'
            'name'  = 'SDMİM PROJE Müze Arşivi (2012–2023)'
            'url'   = 'https://serkanduman.com/sdmimproje'
        }
    }
    if ($dateIso) { $article['datePublished'] = $dateIso }
    if ($keywords.Count -gt 0) { $article['keywords'] = ($keywords -join ', ') }

    $graph = [ordered]@{
        '@context' = 'https://schema.org'
        '@graph'   = @(
            $article,
            [ordered]@{
                '@type'           = 'BreadcrumbList'
                'itemListElement' = @(
                    [ordered]@{ '@type' = 'ListItem'; 'position' = 1; 'name' = 'Ana Sayfa'; 'item' = 'https://serkanduman.com/' },
                    [ordered]@{ '@type' = 'ListItem'; 'position' = 2; 'name' = 'SDMİM PROJE Müze Arşivi'; 'item' = 'https://serkanduman.com/sdmimproje' },
                    [ordered]@{ '@type' = 'ListItem'; 'position' = 3; 'name' = $headline; 'item' = $url }
                )
            }
        )
    }

    try {
        $json = $graph | ConvertTo-Json -Depth 10 -Compress
        $null = $json | ConvertFrom-Json
        $newHtml = Inject-SchemaBlock $html $json
        if ($newHtml -ne $html) {
            [System.IO.File]::WriteAllText($f.FullName, $newHtml, $utf8NoBom)
            $updatedFiles.Add("sdmimproje/$($f.Name)")
        }
    } catch {
        $errors++
        Write-Warning "HATA ($($f.Name)): $_"
    }
}

Write-Output "TAMAMLANDI: Guncellenen dosya sayisi = $($updatedFiles.Count), Hata = $errors"
