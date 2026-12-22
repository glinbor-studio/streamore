/// Whether the playing media offers a real choice of audio or
/// subtitle tracks.
typedef TrackChoices = ({bool audio, bool subtitles});

/// A track button only earns its place when there is something to
/// choose: with no track or a single one it would open a picker with
/// nothing to pick, in live TV, movies and episodes alike.
TrackChoices trackChoices({
  required int audioTracks,
  required int subtitleTracks,
}) => (audio: audioTracks > 1, subtitles: subtitleTracks > 1);
