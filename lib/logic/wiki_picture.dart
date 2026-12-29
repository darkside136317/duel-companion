/// Name of the first picture that YAML Yugi lists for a card on the Yugipedia
/// wiki, or null when there is none yet.
String? wikiPicture(Map<String, dynamic> raw) {
  for (final image in (raw['images'] as List?) ?? const []) {
    if (image case {'image': final String name}) {
      final file = name.trim().replaceAll(' ', '_');
      if (_pictureFile.hasMatch(file)) {
        return file[0].toUpperCase() + file.substring(1);
      }
    }
  }
  return null;
}

final _pictureFile = RegExp(
  r'^[^/\\?#]+\.(png|jpe?g|gif|webp)$',
  caseSensitive: false,
);
