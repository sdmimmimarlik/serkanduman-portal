/*!
 * SDMIM / ZISOFA / SERKANDUMAN Ortak Analiz, Bot ve Sahip Filtresi Motoru
 * - Sahip muafiyeti: Herhangi bir sayfaya ?ben=1 ile bir kez girildiğinde
 *   bu tarayıcı kalıcı olarak istatistiklerden hariç tutulur (?ben=0 ile açılır).
 * - Bot filtresi: Headless tarayıcılar, otomasyon ve bilinen örümcekler
 *   GA4 / GTM / Clarity yüklenmeden kaynaktan engellenir.
 * - Davranış takibi: WhatsApp, telefon, e-posta, haricî geçiş, %75 okuma
 *   ve ön maliyet etkileşimleri temiz GA4 hadisesi (event) olarak kaydedilir.
 */
(function () {
  'use strict';

  var scriptEl = document.currentScript;
  if (!scriptEl) {
    var scripts = document.getElementsByTagName('script');
    for (var i = scripts.length - 1; i >= 0; i--) {
      if (scripts[i].src && scripts[i].src.indexOf('sd-analytics.js') !== -1) {
        scriptEl = scripts[i];
        break;
      }
    }
  }

  var gaId = scriptEl ? (scriptEl.getAttribute('data-ga') || '').trim() : '';
  var gtmId = scriptEl ? (scriptEl.getAttribute('data-gtm') || '').trim() : '';
  var clarityId = scriptEl ? (scriptEl.getAttribute('data-clarity') || '').trim() : '';
  var STORAGE_KEY = 'sd_owner_ignore';

  function showNotice(msg, bg) {
    function render() {
      var box = document.createElement('div');
      box.textContent = msg;
      box.style.cssText =
        'position:fixed;bottom:18px;right:18px;z-index:999999;padding:12px 18px;' +
        'border-radius:8px;font:500 13px/1.4 system-ui,-apple-system,sans-serif;' +
        'color:#fff;background:' + (bg || '#1f2937') + ';box-shadow:0 8px 24px rgba(0,0,0,.28);';
      document.body.appendChild(box);
      setTimeout(function () {
        if (box.parentNode) box.parentNode.removeChild(box);
      }, 4500);
    }
    if (document.body) render();
    else document.addEventListener('DOMContentLoaded', render, { once: true });
  }

  // 1. Sahip muafiyeti parametresi (?ben=1 / ?ben=0)
  try {
    var params = new URLSearchParams(window.location.search || '');
    if (params.get('ben') === '1') {
      localStorage.setItem(STORAGE_KEY, '1');
      params.delete('ben');
      var cleanUrl1 = window.location.pathname + (params.toString() ? '?' + params.toString() : '') + window.location.hash;
      if (window.history && window.history.replaceState) window.history.replaceState({}, '', cleanUrl1);
      showNotice('Sahip modu etkin: Bu cihazın girişleri artık istatistiklere sayılmayacak.', '#14532d');
    } else if (params.get('ben') === '0') {
      localStorage.removeItem(STORAGE_KEY);
      params.delete('ben');
      var cleanUrl0 = window.location.pathname + (params.toString() ? '?' + params.toString() : '') + window.location.hash;
      if (window.history && window.history.replaceState) window.history.replaceState({}, '', cleanUrl0);
      showNotice('Sahip modu kapatıldı: Bu cihaz tekrar sayılacak.', '#7c2d12');
    }
  } catch (e) {}

  // 2. Sahip cihazı ise tamamen durdur
  var isOwner = false;
  try {
    isOwner = localStorage.getItem(STORAGE_KEY) === '1';
  } catch (e) {}

  if (isOwner) {
    if (gaId) window['ga-disable-' + gaId] = true;
    return;
  }

  // 3. Yerel ortam veya önizleme kontrolü
  var host = (window.location.hostname || '').toLowerCase();
  if (
    window.location.protocol === 'file:' ||
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === ''
  ) {
    if (gaId) window['ga-disable-' + gaId] = true;
    return;
  }

  // 4. Bot, örümcek ve headless tarayıcı filtresi
  function isBot() {
    if (navigator.webdriver) return true;
    if (window.callPhantom || window._phantom || window.__nightmare || window.Cypress) return true;
    var ua = (navigator.userAgent || '').toLowerCase();
    if (!ua) return true;
    var botRegex =
      /bot|crawl|spider|slurp|mediapartners|headlesschrome|phantomjs|selenium|playwright|puppeteer|lighthouse|pagespeed|gtmetrix|pingdom|uptime|statuscake|ahrefs|semrush|mj12bot|dotbot|bytespider|gptbot|claudebot|anthropic|ccbot|petalbot|yandexbot|bingpreview|facebookexternalhit|whatsapp|telegrambot|twitterbot|linkedinbot|discordbot|applebot|duckduckbot|sogou|exabot|baiduspider|curl|wget|python-requests|go-http-client|scrapy|axios|node-fetch|postman/i;
    if (botRegex.test(ua)) return true;
    return false;
  }

  if (isBot()) {
    if (gaId) window['ga-disable-' + gaId] = true;
    return;
  }

  // 5. Temiz insan ziyareti -> GA4 yükle
  if (gaId) {
    window.dataLayer = window.dataLayer || [];
    window.gtag = window.gtag || function () { window.dataLayer.push(arguments); };
    window.gtag('js', new Date());
    window.gtag('config', gaId, { anonymize_ip: true });

    var gaScript = document.createElement('script');
    gaScript.async = true;
    gaScript.src = 'https://www.googletagmanager.com/gtag/js?id=' + encodeURIComponent(gaId);
    document.head.appendChild(gaScript);
  }

  // 6. Opsiyonel GTM yükle (ör. serkanduman.com)
  if (gtmId) {
    window.dataLayer = window.dataLayer || [];
    window.dataLayer.push({ 'gtm.start': new Date().getTime(), event: 'gtm.js' });
    var gtmScript = document.createElement('script');
    gtmScript.async = true;
    gtmScript.src = 'https://www.googletagmanager.com/gtm.js?id=' + encodeURIComponent(gtmId);
    document.head.appendChild(gtmScript);
  }

  // 7. Opsiyonel Microsoft Clarity yükle (ileride ID eklenirse otomatik devreye girer)
  if (clarityId) {
    (function (c, l, a, r, i, t, y) {
      c[a] = c[a] || function () { (c[a].q = c[a].q || []).push(arguments); };
      t = l.createElement(r); t.async = 1; t.src = 'https://www.clarity.ms/tag/' + i;
      y = l.getElementsByTagName(r)[0]; y.parentNode.insertBefore(t, y);
    })(window, document, 'clarity', 'script', clarityId);
  }

  // 8. Davranış Hadiseleri (Event Tracking)
  function sendEvent(name, params) {
    if (typeof window.gtag === 'function') {
      window.gtag('event', name, params || {});
    }
  }

  document.addEventListener('click', function (e) {
    var link = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!link) return;
    var href = (link.getAttribute('href') || '').trim();
    if (!href || href.charAt(0) === '#') return;

    var lower = href.toLowerCase();
    if (lower.indexOf('wa.me') !== -1 || lower.indexOf('whatsapp.com') !== -1) {
      sendEvent('whatsapp_click', { link_url: href, page_path: window.location.pathname });
    } else if (lower.indexOf('tel:') === 0) {
      sendEvent('phone_click', { link_url: href, page_path: window.location.pathname });
    } else if (lower.indexOf('mailto:') === 0) {
      sendEvent('email_click', { link_url: href, page_path: window.location.pathname });
    } else if (/^https?:\/\//i.test(href)) {
      try {
        var targetHost = new URL(href).hostname.replace(/^www\./, '').toLowerCase();
        var currentHost = host.replace(/^www\./, '');
        if (targetHost && targetHost !== currentHost) {
          sendEvent('outbound_click', { target_domain: targetHost, link_url: href, page_path: window.location.pathname });
          if (targetHost === 'zisofa.com') {
            sendEvent('sdmim_to_zisofa', { source_domain: currentHost, page_path: window.location.pathname });
          }
        }
      } catch (err) {}
    }

    // İMC sayfasından ön maliyet hesaplayıcısına geçiş takibi
    var pLower = (window.location.pathname || '').toLowerCase();
    if ((pLower.indexOf('imc') !== -1 || pLower.indexOf('imece') !== -1) && lower.indexOf('maliyet') !== -1) {
      sendEvent('imc_to_maliyet', { page_path: window.location.pathname });
    }
  }, true);

  // %75 okuma derinliği (gerçek ilgi ölçümü)
  var scrolled75 = false;
  window.addEventListener('scroll', function () {
    if (scrolled75) return;
    var docHeight = Math.max(document.documentElement.scrollHeight, document.body ? document.body.scrollHeight : 0);
    if (docHeight < 900) return;
    var ratio = (window.scrollY + window.innerHeight) / docHeight;
    if (ratio >= 0.75) {
      scrolled75 = true;
      sendEvent('scroll_75', { page_path: window.location.pathname });
    }
  }, { passive: true });

  // Ön maliyet sayfası etkileşim takibi
  var curPath = (window.location.pathname || '').toLowerCase();
  if (curPath.indexOf('maliyet') !== -1) {
    var costSent = false;
    document.addEventListener('change', function () {
      if (costSent) return;
      costSent = true;
      sendEvent('cost_calculate', { page_path: window.location.pathname });
    }, true);
  }

  // İMC sayfası form ve harita etkileşim takibi
  if (curPath.indexOf('imc') !== -1 || curPath.indexOf('imece') !== -1) {
    var imcFormSent = false;
    var imcMapSent = false;
    document.addEventListener('focusin', function (e) {
      if (imcFormSent) return;
      var tag = e.target && e.target.tagName ? e.target.tagName.toLowerCase() : '';
      if (tag === 'input' || tag === 'select' || tag === 'textarea') {
        imcFormSent = true;
        sendEvent('imc_form_start', { page_path: window.location.pathname });
      }
    }, true);
    document.addEventListener('click', function (e) {
      if (imcMapSent) return;
      var el = e.target && e.target.closest ? e.target.closest('#map, .leaflet-container, [id*="map"], [class*="map"]') : null;
      if (el) {
        imcMapSent = true;
        sendEvent('imc_map_interact', { page_path: window.location.pathname });
      }
    }, true);
  }
})();
