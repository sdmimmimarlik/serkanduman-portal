/**
 * Dr. Mimar Serkan Duman Portalı - Harici Bağlantı Yöneticisi (external-links.js)
 * serkanduman.com haricindeki tüm sitelere (sdmim.com, zisofa.com, youtube, twitter, instagram, kitap siteleri vb.)
 * verilen tüm bağlantıların otomatik olarak başka pencerede/sekmede (target="_blank" rel="noopener noreferrer")
 * açılmasını temin eder.
 */
(function() {
  'use strict';

  function isExternal(href) {
    if (!href) return false;
    if (/^(#|javascript:|mailto:|tel:|data:)/i.test(href.trim())) return false;
    
    try {
      var targetUrl = new URL(href, window.location.href);
      if (targetUrl.protocol !== 'http:' && targetUrl.protocol !== 'https:') return false;

      var currentHost = window.location.hostname.toLowerCase().replace(/^www\./, '');
      var targetHost = targetUrl.hostname.toLowerCase().replace(/^www\./, '');

      // serkanduman.com ve alt alan adları haricindeki her yer haricidir (sdmim.com, zisofa.com dahil)
      if (targetHost === 'serkanduman.com' || targetHost.endsWith('.serkanduman.com')) {
        return false;
      }
      
      // Yerel test ortamı desteği
      if (currentHost && (currentHost === 'localhost' || currentHost === '127.0.0.1')) {
        if (targetHost === currentHost) return false;
      }

      return true;
    } catch(e) {
      return false;
    }
  }

  function applyExternalAttributes(a) {
    if (!a) return;
    var href = a.getAttribute('href');
    if (isExternal(href)) {
      a.setAttribute('target', '_blank');
      var rel = (a.getAttribute('rel') || '').trim();
      var relParts = rel ? rel.split(/\s+/) : [];
      if (relParts.indexOf('noopener') === -1) relParts.push('noopener');
      if (relParts.indexOf('noreferrer') === -1) relParts.push('noreferrer');
      a.setAttribute('rel', relParts.join(' '));
    }
  }

  function processAllLinks() {
    try {
      var links = document.querySelectorAll('a[href]');
      for (var i = 0; i < links.length; i++) {
        applyExternalAttributes(links[i]);
      }
    } catch(err) {}
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', processAllLinks);
  } else {
    processAllLinks();
  }

  if (typeof MutationObserver !== 'undefined') {
    var observer = new MutationObserver(function(mutations) {
      for (var i = 0; i < mutations.length; i++) {
        var addedNodes = mutations[i].addedNodes;
        for (var j = 0; j < addedNodes.length; j++) {
          var node = addedNodes[j];
          if (node.nodeType === 1) {
            if (node.tagName === 'A' && node.hasAttribute('href')) {
              applyExternalAttributes(node);
            }
            var childLinks = node.querySelectorAll ? node.querySelectorAll('a[href]') : [];
            for (var k = 0; k < childLinks.length; k++) {
              applyExternalAttributes(childLinks[k]);
            }
          }
        }
      }
    });
    var rootElem = document.documentElement || document.body;
    if (rootElem) {
      observer.observe(rootElem, { childList: true, subtree: true });
    }
  }

  document.addEventListener('click', function(e) {
    var a = e.target.closest('a[href]');
    if (!a) return;
    var href = a.getAttribute('href');
    if (isExternal(href)) {
      a.setAttribute('target', '_blank');
      var rel = (a.getAttribute('rel') || '').trim();
      var relParts = rel ? rel.split(/\s+/) : [];
      if (relParts.indexOf('noopener') === -1) relParts.push('noopener');
      if (relParts.indexOf('noreferrer') === -1) relParts.push('noreferrer');
      a.setAttribute('rel', relParts.join(' '));
    }
  }, true);
})();
