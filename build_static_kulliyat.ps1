$ErrorActionPreference = 'Stop'

$baseDir = 'C:\Users\CASPER\Desktop\serkanduman-portal'
$makalelerPath = Join-Path $baseDir 'makaleler.html'
$sitemapPath = Join-Path $baseDir 'sitemap.xml'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Escape-Html([string]$s) {
  if ([string]::IsNullOrEmpty($s)) { return '' }
  return [System.Net.WebUtility]::HtmlEncode($s)
}

# 1) makaleler.html icinden articlesData JSON dizisini oku (tescilli metinlere dokunmadan)
$rawHtml = [System.IO.File]::ReadAllText($makalelerPath, $utf8NoBom)
$m = [regex]::Match($rawHtml, 'const articlesData = (\[[\s\S]*?\]);\s*\r?\n\s*(?:let|var|const|function)')
if (-not $m.Success) {
  throw "makaleler.html icinde articlesData bulunamadi."
}
$articles = $m.Groups[1].Value | ConvertFrom-Json

# 2) URL esleme tablosu (deprem-raporu-1 ve 2 zaten mustakil sayfaya sahip)
$routeMap = @{
  'kitap-dogubati-ayriminda'                        = @{ Dir='kitaplar';  File='dogu-bati-ayriminda-aslinda-mimarlik-sehircilik-ve-sanat.html'; Kind='Book';        SectionLabel='Telif Kitaplar';      Priority='0.9'; Isbn='9789755486024'; Publisher='Kaknüs Yayınları' }
  'kitap-elvan'                                     = @{ Dir='kitaplar';  File='elvan.html';                                                      Kind='Book';        SectionLabel='Telif Kitaplar';      Priority='0.9'; Isbn='';              Publisher='Kitapyurdu Doğrudan Yayıncılık (KDY)' }
  'doktora-tezi-konut-politikalari'                 = @{ Dir='tezler';    File='turkiyede-konut-politikalari-doktora-tezi.html';                  Kind='Thesis';      SectionLabel='Akademik Tezler';     Priority='0.9'; Degree='Doctor of Philosophy (PhD) in Architecture'; Advisor='Prof. Dr. Nuran Kara Pilehvarian'; Year='2024' }
  'yuksek-lisans-postmodern-mimar'                  = @{ Dir='tezler';    File='postmodern-dunyada-birey-olarak-mimar.html';                      Kind='Thesis';      SectionLabel='Akademik Tezler';     Priority='0.9'; Degree='Master of Science (MSc) in Architecture';      Advisor='Prof. Dr. Nuran Kara Pilehvarian'; Year='2014' }
  'dunya-toprak-yapi-standartlari-din-nzs-astm'     = @{ Dir='makaleler'; File='dunya-toprak-yapi-standartlari-din-nzs-astm.html';                Kind='TechArticle'; SectionLabel='Teknik Külliyat';     Priority='0.85' }
}

$generatedUrls = New-Object System.Collections.Generic.List[object]
$allItemsMeta = New-Object System.Collections.Generic.List[object]

foreach ($art in $articles) {
  if ($art.slug -eq 'deprem-raporu-1' -or $art.slug -eq 'deprem-raporu-2') {
    continue
  }
  if ($routeMap.ContainsKey($art.slug)) {
    $cfg = $routeMap[$art.slug]
  } else {
    $cfg = @{ Dir='makaleler'; File="$($art.slug).html"; Kind='Article'; SectionLabel='Telif Makaleler & Matbuat'; Priority='0.8' }
  }
  $relPath = "$($cfg.Dir)/$($cfg.File)"
  $allItemsMeta.Add([PSCustomObject]@{
    Article  = $art
    Config   = $cfg
    RelPath  = $relPath
    FullUrl  = "https://serkanduman.com/$relPath"
  })
}

# 3) Mustakil HTML sayfalarini uret
$createdCount = 0
foreach ($entry in $allItemsMeta) {
  $art = $entry.Article
  $cfg = $entry.Config
  $relPath = $entry.RelPath
  $fullUrl = $entry.FullUrl

  $targetDir = Join-Path $baseDir $cfg.Dir
  if (-not (Test-Path $targetDir)) {
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
  }
  $targetFile = Join-Path $targetDir $cfg.File

  $escTitle = Escape-Html $art.title
  $escExcerpt = Escape-Html $art.excerpt
  $escFormat = Escape-Html $art.format
  $escReadTime = Escape-Html $art.read_time
  $escSignature = Escape-Html $art.signature
  $escSectionLabel = Escape-Html $cfg.SectionLabel

  # JSON-LD nesnesi
  $mainEntity = [ordered]@{
    '@type'       = $cfg.Kind
    '@id'         = "$fullUrl#work"
    'url'         = $fullUrl
    'inLanguage'  = 'tr'
    'description' = $art.excerpt
    'author'      = [ordered]@{
      '@type' = 'Person'
      '@id'   = 'https://serkanduman.com/#person'
      'name'  = 'Dr. Mimar Serkan Duman'
      'url'   = 'https://serkanduman.com/'
    }
    'mainEntityOfPage' = [ordered]@{
      '@type' = 'WebPage'
      '@id'   = $fullUrl
    }
  }

  if ($cfg.Kind -eq 'Book') {
    $mainEntity['name'] = $art.title
    $mainEntity['bookFormat'] = 'https://schema.org/Paperback'
    if ($cfg.Isbn) { $mainEntity['isbn'] = $cfg.Isbn }
    if ($cfg.Publisher) {
      $mainEntity['publisher'] = [ordered]@{ '@type' = 'Organization'; 'name' = $cfg.Publisher }
    }
    if ($art.external_url) { $mainEntity['sameAs'] = $art.external_url }
  } elseif ($cfg.Kind -eq 'Thesis') {
    $mainEntity['name'] = $art.title
    $mainEntity['headline'] = $art.title
    $mainEntity['inSupportOf'] = $cfg.Degree
    $mainEntity['sourceOrganization'] = [ordered]@{
      '@type' = 'CollegeOrUniversity'
      'name'  = 'Yıldız Teknik Üniversitesi'
    }
  } else {
    $mainEntity['headline'] = $art.title
    $mainEntity['publisher'] = [ordered]@{
      '@type' = 'Person'
      '@id'   = 'https://serkanduman.com/#person'
      'name'  = 'Dr. Mimar Serkan Duman'
    }
  }

  $breadcrumb = [ordered]@{
    '@type' = 'BreadcrumbList'
    'itemListElement' = @(
      [ordered]@{ '@type'='ListItem'; 'position'=1; 'name'='Ana Sayfa'; 'item'='https://serkanduman.com/' },
      [ordered]@{ '@type'='ListItem'; 'position'=2; 'name'='Makaleler ve Külliyat'; 'item'='https://serkanduman.com/makaleler.html' },
      [ordered]@{ '@type'='ListItem'; 'position'=3; 'name'=$art.title; 'item'=$fullUrl }
    )
  }

  $jsonLdObj = [ordered]@{
    '@context' = 'https://schema.org'
    '@graph'   = @($mainEntity, $breadcrumb)
  }
  $jsonLdStr = $jsonLdObj | ConvertTo-Json -Depth 8

  # Bolumler HTML (tescilli metinler harfiyen korunur)
  $sectionsSb = New-Object System.Text.StringBuilder
  foreach ($sec in @($art.sections)) {
    $h = Escape-Html $sec.heading
    [void]$sectionsSb.AppendLine("        <section class=""mb-8"">")
    if (-not [string]::IsNullOrWhiteSpace($sec.heading)) {
      [void]$sectionsSb.AppendLine("          <h2 class=""text-xl sm:text-2xl font-bold text-[#f5d09b] serif-title mb-3.5 tracking-tight"">$h</h2>")
    }
    $paras = ($sec.text -split "\r?\n\r?\n")
    foreach ($p in $paras) {
      $pt = $p.Trim()
      if ($pt.Length -gt 0) {
        $ep = (Escape-Html $pt) -replace "\r?\n", "<br>"
        [void]$sectionsSb.AppendLine("          <p class=""text-zinc-200 text-base leading-8 mb-4 font-sans"">$ep</p>")
      }
    }
    [void]$sectionsSb.AppendLine("        </section>")
  }

  # Etiketler HTML
  $tagsSb = New-Object System.Text.StringBuilder
  $tagNames = @($art.tag_names)
  $tagKeys  = @($art.tags)
  for ($ti = 0; $ti -lt $tagNames.Count; $ti++) {
    $tn = Escape-Html $tagNames[$ti]
    $tk = if ($ti -lt $tagKeys.Count) { [System.Uri]::EscapeDataString($tagKeys[$ti]) } else { 'all' }
    [void]$tagsSb.AppendLine("          <a href=""/makaleler.html?tag=$tk"" class=""px-2.5 py-1 rounded border border-zinc-700 bg-zinc-900/80 text-zinc-300 hover:border-[#e6b87d] hover:text-[#f5d09b] text-xs font-mono transition"">$tn</a>")
  }

  # Harici kaynak / PDF / Mutalaa kaydi kutusu
  $actionSb = New-Object System.Text.StringBuilder
  if ($art.pdf_url) {
    $pdfEsc = Escape-Html $art.pdf_url
    [void]$actionSb.AppendLine(@"
      <div class="mt-8 p-5 rounded-xl border border-[#e6b87d]/40 bg-[#e6b87d]/10 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <span class="text-[11px] font-mono font-bold text-[#e6b87d] uppercase tracking-wider block">Tam Metin PDF Belgesi</span>
          <p class="text-xs text-zinc-300 mt-1">Bu çalışmanın tam metin PDF nüshasını doğrudan indirebilir veya tarayıcıda inceleyebilirsiniz.</p>
        </div>
        <a href="$pdfEsc" target="_blank" rel="noopener" class="px-4 py-2 rounded-lg bg-[#e6b87d] text-zinc-950 font-mono font-bold text-xs hover:bg-[#f5d09b] transition whitespace-nowrap text-center">PDF Nüshasını Aç &rarr;</a>
      </div>
"@)
  }
  if ($art.external_url) {
    $extEsc = Escape-Html $art.external_url
    $btnText = if ($cfg.Kind -eq 'Book') { "Kitapyurdu'nda İncele ↗" } else { "Yayın Mecrasını İncele ↗" }
    $boxTitle = if ($cfg.Kind -eq 'Book') { "Eser Temin & Bibliyografik Kayıt" } else { "Matbuat & Yayın Kaynağı" }
    [void]$actionSb.AppendLine(@"
      <div class="mt-8 p-5 rounded-xl border border-zinc-700 bg-zinc-900/80 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <span class="text-[11px] font-mono font-bold text-[#e6b87d] uppercase tracking-wider block">$boxTitle</span>
          <p class="text-xs text-zinc-300 mt-1">$escSignature</p>
        </div>
        <a href="$extEsc" target="_blank" rel="noopener" class="px-4 py-2 rounded-lg border border-[#e6b87d]/60 bg-[#e6b87d]/15 text-[#f5d09b] font-mono font-bold text-xs hover:bg-[#e6b87d]/25 transition whitespace-nowrap text-center">$btnText</a>
      </div>
"@)
  }
  if ($art.youtube_url) {
    $ytEsc = Escape-Html $art.youtube_url
    [void]$actionSb.AppendLine(@"
      <div class="mt-8 p-5 rounded-xl border border-zinc-800 bg-zinc-900/60 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <span class="text-[11px] font-mono font-bold text-zinc-400 uppercase tracking-wider block">İlgili Mütalaa Kaydı</span>
          <p class="text-xs text-zinc-400 mt-1">Bu mevzu üzerine ilgili konuşma kaydını mütalaa etmek için YouTube arşivine geçebilirsiniz.</p>
        </div>
        <a href="$ytEsc" target="_blank" rel="noopener" class="px-4 py-2 rounded-lg border border-zinc-700 bg-zinc-900 text-zinc-200 font-mono font-semibold text-xs hover:border-[#e6b87d] hover:text-[#f5d09b] transition whitespace-nowrap text-center">Mütalaa Kaydı ↗</a>
      </div>
"@)
  }

  # Ilgili eserler (en fazla 4 adet baska eser)
  $related = $allItemsMeta | Where-Object { $_.Article.slug -ne $art.slug } | Select-Object -First 4
  $relSb = New-Object System.Text.StringBuilder
  foreach ($r in $related) {
    $rt = Escape-Html $r.Article.title
    $rf = Escape-Html $r.Article.format
    [void]$relSb.AppendLine(@"
        <a href="/$($r.RelPath)" class="p-4 rounded-lg border border-zinc-800 bg-zinc-900/60 hover:border-[#e6b87d]/60 transition block group">
          <span class="text-[10px] font-mono text-[#e6b87d] uppercase tracking-wider">$rf</span>
          <h3 class="text-sm font-bold text-zinc-100 group-hover:text-[#f5d09b] mt-1 leading-snug">$rt</h3>
        </a>
"@)
  }

  $htmlDoc = @"
<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$escTitle | Dr. Mimar Serkan Duman</title>
  <meta name="description" content="$escExcerpt">
  <meta name="author" content="Dr. Mimar Serkan Duman">
  <link rel="canonical" href="$fullUrl">
  <link rel="alternate" type="text/plain" href="https://serkanduman.com/llms.txt" title="LLM Context">
  <meta property="og:type" content="article">
  <meta property="og:url" content="$fullUrl">
  <meta property="og:title" content="$escTitle | Dr. Mimar Serkan Duman">
  <meta property="og:description" content="$escExcerpt">
  <meta property="og:image" content="https://serkanduman.com/images/og-preview.jpg">
  <meta property="og:site_name" content="Dr. Mimar Serkan Duman">
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="$escTitle | Dr. Mimar Serkan Duman">
  <meta name="twitter:description" content="$escExcerpt">
  <meta name="twitter:image" content="https://serkanduman.com/images/og-preview.jpg">
  <link rel="icon" type="image/x-icon" href="/favicon.ico?v=2">
  <link rel="icon" type="image/png" sizes="32x32" href="/images/favicon.png?v=2">
  <link rel="apple-touch-icon" href="/images/favicon.png?v=2">
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@300;400;500;600;700&family=Playfair+Display:ital,wght@0,500;0,600;0,700;1,400&family=JetBrains+Mono:wght@400;500;600&display=swap" rel="stylesheet">
  <style>
    :root { --bg-dark: #0a0b0e; }
    body { background-color: var(--bg-dark); color: #f1f1f3; font-family: 'Plus Jakarta Sans', sans-serif; }
    .serif-title { font-family: 'Playfair Display', serif; }
  </style>
  <script type="application/ld+json">
$jsonLdStr
  </script>
  <script src="/js/sd-analytics.js" data-ga="G-XT3T2YCGQD" data-gtm="GTM-NM3XR3ZS"></script>
</head>
<body class="min-h-screen flex flex-col justify-between antialiased selection:bg-[#d97746]/30 selection:text-white">
  <header class="border-b border-zinc-800 bg-[#08090b]/85 backdrop-blur-md sticky top-0 z-40">
    <div class="max-w-4xl mx-auto px-4 sm:px-6 py-4 flex flex-col sm:flex-row items-center justify-between gap-3">
      <a href="/" class="hover:opacity-85 transition text-center sm:text-left">
        <span class="text-sm font-mono font-bold tracking-[0.22em] text-white uppercase block">Dr. Mimar Serkan Duman</span>
        <span class="text-[11px] text-zinc-400 font-mono">Mimarlık Tarihi ve Nazariyesi &middot; Fıtrî Toprak Mimarlığı &middot; Müellif</span>
      </a>
      <nav class="flex flex-wrap items-center justify-center gap-2 text-xs font-mono font-semibold">
        <a href="/" class="px-3 py-1.5 rounded border border-zinc-700 bg-zinc-900 text-zinc-300 hover:text-white transition">Ana Sayfa</a>
        <a href="/makaleler.html" class="px-3 py-1.5 rounded border border-[#e6b87d]/50 bg-[#e6b87d]/10 text-[#f5d09b] hover:bg-[#e6b87d]/20 transition">Tüm Külliyat</a>
        <a href="https://sdmim.com" target="_blank" rel="noopener" class="px-3 py-1.5 rounded border border-zinc-700 bg-zinc-900 text-zinc-300 hover:text-white transition">SDMIM ↗</a>
        <a href="https://www.zisofa.com" target="_blank" rel="noopener" class="px-3 py-1.5 rounded border border-zinc-700 bg-zinc-900 text-zinc-300 hover:text-white transition">ZISOFA ↗</a>
      </nav>
    </div>
  </header>

  <main class="max-w-4xl mx-auto px-4 sm:px-6 py-10 w-full flex-1">
    <nav aria-label="Breadcrumb" class="text-xs font-mono text-zinc-400 mb-6 flex flex-wrap items-center gap-1.5">
      <a href="/" class="hover:text-[#f5d09b] transition">Ana Sayfa</a>
      <span>/</span>
      <a href="/makaleler.html" class="hover:text-[#f5d09b] transition">Külliyat</a>
      <span>/</span>
      <span class="text-[#e6b87d]">$escSectionLabel</span>
    </nav>

    <article class="rounded-2xl border border-zinc-800 bg-zinc-950/70 p-6 sm:p-10 shadow-2xl">
      <header class="pb-6 mb-8 border-b border-zinc-800">
        <div class="flex flex-wrap items-center gap-2 text-xs font-mono mb-3">
          <span class="px-2.5 py-1 rounded bg-[#e6b87d]/15 border border-[#e6b87d]/40 text-[#f5d09b] font-semibold uppercase tracking-wider">$escFormat</span>
          <span class="text-zinc-400">$escReadTime</span>
        </div>
        <h1 class="text-2xl sm:text-4xl font-bold text-white serif-title leading-tight tracking-tight">$escTitle</h1>
        <p class="text-sm sm:text-base text-zinc-300 mt-4 leading-relaxed italic border-l-2 border-[#e6b87d]/60 pl-4">$escExcerpt</p>
        <div class="mt-5 text-xs font-mono text-zinc-400">$escSignature</div>
      </header>

      <div class="prose prose-invert max-w-none">
$($sectionsSb.ToString())
      </div>

$($actionSb.ToString())

      <div class="mt-10 pt-6 border-t border-zinc-800">
        <span class="text-[11px] font-mono uppercase tracking-wider text-zinc-400 block mb-3">Mevzu ve Mefhum Etiketleri</span>
        <div class="flex flex-wrap gap-2">
$($tagsSb.ToString())
        </div>
      </div>
    </article>

    <section class="mt-12">
      <div class="flex items-center justify-between mb-4">
        <h2 class="text-xs font-mono font-bold uppercase tracking-widest text-[#e6b87d]">Külliyattan Diğer Eserler</h2>
        <a href="/makaleler.html" class="text-xs font-mono text-zinc-400 hover:text-[#f5d09b] transition">Tamamını Gör &rarr;</a>
      </div>
      <div class="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
$($relSb.ToString())
      </div>
    </section>
  </main>

  <footer class="border-t border-zinc-800 bg-[#08090b] py-6 mt-12">
    <div class="max-w-4xl mx-auto px-4 sm:px-6 flex flex-col sm:flex-row items-center justify-between gap-3 text-xs font-mono text-zinc-400">
      <span>&copy; Dr. Mimar Serkan Duman &middot; serkanduman.com</span>
      <div class="flex items-center gap-4">
        <a href="/" class="hover:text-white transition">Ana Sayfa</a>
        <a href="/makaleler.html" class="hover:text-white transition">Külliyat</a>
        <a href="https://sdmim.com" target="_blank" rel="noopener" class="hover:text-white transition">SDMIM</a>
        <a href="https://www.zisofa.com" target="_blank" rel="noopener" class="hover:text-white transition">ZISOFA</a>
      </div>
    </div>
  </footer>
</body>
</html>
"@

  [System.IO.File]::WriteAllText($targetFile, $htmlDoc, $utf8NoBom)
  $createdCount++
  $generatedUrls.Add([PSCustomObject]@{ Url=$fullUrl; RelPath=$relPath; Priority=$cfg.Priority })
}

# 4) sitemap.xml guncelle (yeni URL'leri tekrarsiz olarak ekle)
$smText = [System.IO.File]::ReadAllText($sitemapPath, $utf8NoBom)
$addedSm = 0
$insertSb = New-Object System.Text.StringBuilder
foreach ($u in $generatedUrls) {
  if ($smText -notmatch [regex]::Escape($u.Url)) {
    [void]$insertSb.AppendLine("  <url>")
    [void]$insertSb.AppendLine("    <loc>$($u.Url)</loc>")
    [void]$insertSb.AppendLine("    <lastmod>2026-12-14</lastmod>")
    [void]$insertSb.AppendLine("    <changefreq>monthly</changefreq>")
    [void]$insertSb.AppendLine("    <priority>$($u.Priority)</priority>")
    [void]$insertSb.AppendLine("  </url>")
    $addedSm++
  }
}
if ($addedSm -gt 0) {
  $smText = $smText -replace '</urlset>', ($insertSb.ToString() + '</urlset>')
  [System.IO.File]::WriteAllText($sitemapPath, $smText, $utf8NoBom)
}

Write-Output "URETILEN_SAYFA: $createdCount"
Write-Output "SITEMAP_EKLENEN: $addedSm"
$generatedUrls | ForEach-Object { Write-Output "  + $($_.RelPath)" }
