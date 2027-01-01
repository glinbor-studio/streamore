final _tmdbSize = RegExp(r'^(https?://image\.tmdb\.org/t/p/)[^/]+/');

/// [url] as the large image for the header of a detail page.
///
/// Providers often link TMDB at 780 px, which a TV stretches to 3840 px.
/// TMDB serves every image at its original size too, so ask for that;
/// any other address is kept as it is.
String? headerImageUrl(String? url) =>
    url?.replaceFirstMapped(_tmdbSize, (m) => '${m.group(1)}original/');
