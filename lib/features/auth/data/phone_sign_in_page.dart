import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:streamora/features/auth/data/phone_sign_in_cipher.dart';

/// Page the phone opens. With a value in [m3u] it only offers that kind of
/// account.
String phoneSignInPage({bool? m3u}) =>
    _page.replaceFirst('__ONLY__', switch (m3u) {
      null => '',
      true => 'm3u',
      false => 'xtream',
    });

/// Only the style and script of the page may run, and it can only talk to
/// the television.
final String phoneSignInPolicy = phonePagePolicy(
  style: phonePageStyle,
  script: _script,
);

/// Policy of a page for the phone with only that [style] and [script].
String phonePagePolicy({required String style, required String script}) =>
    "default-src 'none'; style-src '${_hash(style)}'; "
    "script-src '${_hash(script)}'; connect-src 'self'; "
    "base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

String _hash(String source) =>
    'sha256-${base64Encode(sha256.convert(utf8.encode(source)).bytes)}';

/// Look of the pages for the phone.
const phonePageStyle = '''
:root { color-scheme: dark; }
* { box-sizing: border-box; }
[hidden] { display: none !important; }
body { margin: 0; background: #060606; color: #f7f7f7; font: 16px/1.5 system-ui, sans-serif; }
main { max-width: 440px; margin: 0 auto; padding: 32px 20px; }
h1 { margin: 0 0 4px; font-size: 26px; }
p { margin: 0 0 20px; color: #a9a9b0; }
fieldset { display: flex; gap: 12px; margin: 0 0 20px; padding: 0; border: 0; }
fieldset label { flex: 1; margin: 0; padding: 12px; border: 1px solid #55555c; border-radius: 10px; color: #f7f7f7; text-align: center; }
fieldset label:has(:checked) { background: #f7f7f7; color: #060606; font-weight: 600; }
fieldset label:has(:focus-visible) { outline: 3px solid #3ba7ff; outline-offset: 2px; }
fieldset input { position: absolute; width: 1px; height: 1px; opacity: 0; }
label { display: block; margin: 0 0 16px; color: #a9a9b0; }
label input { display: block; width: 100%; margin-top: 6px; padding: 13px; border: 1px solid #55555c; border-radius: 10px; background: #26262b; color: #f7f7f7; font: inherit; }
label input:focus { outline: 2px solid #3ba7ff; }
button { width: 100%; margin-top: 8px; padding: 14px; border: 0; border-radius: 10px; background: #f7f7f7; color: #060606; font: inherit; font-weight: 700; }
button:disabled { opacity: .6; }
#message { min-height: 24px; margin: 16px 0 0; color: #ff6b70; }
''';

const _script =
    '''
$phoneSignInCipherScript
const form = document.querySelector('form');
const message = document.querySelector('#message');
const button = document.querySelector('button');
const only = document.body.dataset.only;
const fromLink = location.hash.slice(1);
history.replaceState(null, '', location.pathname);
form.code.value = fromLink;
form.code.closest('label').hidden = fromLink !== '';
if (only) {
  form.kind.value = only;
  document.querySelector('fieldset').hidden = true;
}
function show() {
  for (const part of document.querySelectorAll('[data-kind]')) {
    const active = part.dataset.kind === form.kind.value;
    part.hidden = !active;
    for (const input of part.querySelectorAll('input')) input.disabled = !active;
  }
  message.textContent = '';
}
form.addEventListener('change', event => { if (event.target.name === 'kind') show(); });
show();
form.addEventListener('submit', async event => {
  event.preventDefault();
  const code = form.code.value.toUpperCase().replace(/[^A-Z0-9]/g, '');
  const account = Object.fromEntries(new FormData(form));
  delete account.code;
  button.disabled = true;
  button.textContent = 'Comprobando…';
  message.textContent = '';
  try {
    const response = await fetch('/account', { method: 'POST', body: seal(code, JSON.stringify(account)) });
    const answer = await response.json();
    if (response.ok) {
      form.reset();
      form.hidden = true;
      document.querySelector('h1').textContent = 'Listo';
      document.querySelector('p').textContent = 'Ya puedes seguir en la tele y cerrar esta página.';
      return;
    }
    if (response.status === 403) form.code.closest('label').hidden = false;
    message.textContent = answer.error;
  } catch (_) {
    message.textContent = 'No se pudo hablar con la tele. Comprueba que el código sigue en pantalla y que el móvil está en la misma red wifi.';
  } finally {
    button.disabled = false;
    button.textContent = 'Enviar a la tele';
  }
});
''';

const _page =
    '''
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Streamore</title>
<style>$phonePageStyle</style>
</head>
<body data-only="__ONLY__">
<main>
<h1>Tu cuenta en la tele</h1>
<p>Los datos van cifrados y directos a tu tele, sin pasar por ningún servidor nuestro.</p>
<form autocomplete="off">
<fieldset aria-label="Tipo de cuenta">
<label><input type="radio" name="kind" value="xtream" checked>Xtream</label>
<label><input type="radio" name="kind" value="m3u">Lista M3U</label>
</fieldset>
<label>Código que muestra la tele<input name="code" required autocapitalize="characters" spellcheck="false"></label>
<div data-kind="xtream">
<label>Servidor<input name="server" required inputmode="url" autocapitalize="none" spellcheck="false" placeholder="example.com:8080"></label>
<label>Usuario<input name="username" required autocapitalize="none" spellcheck="false"></label>
<label>Contraseña<input name="password" type="password" required></label>
</div>
<div data-kind="m3u">
<label>URL de la lista M3U<input name="playlistUrl" required inputmode="url" autocapitalize="none" spellcheck="false" placeholder="https://example.com/lista.m3u"></label>
<label>URL de la guía EPG (opcional)<input name="epgUrl" inputmode="url" autocapitalize="none" spellcheck="false" placeholder="https://example.com/guia.xml"></label>
</div>
<button>Enviar a la tele</button>
</form>
<p id="message" role="alert"></p>
</main>
<script>$_script</script>
</body>
</html>
''';
