(function () {
  if (window.location.protocol !== 'http:' && window.location.protocol !== 'https:') {
    return;
  }
  var lang = (navigator.language || (navigator.languages && navigator.languages[0]) || 'en').toLowerCase();
  var target = '/en/';
  if (lang.indexOf('ko') === 0) {
    target = '/ko/';
  } else if (lang.indexOf('ja') === 0) {
    target = '/ja/';
  }
  window.location.replace(target);
})();
