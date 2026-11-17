String statusLabel(Object? value) {
  final words = value?.toString().trim() ?? '';
  if (words.isEmpty) return 'Unknown';
  return words
      .split('_')
      .map(
        (word) =>
            word.isEmpty ? '' : '${word[0]}${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}
