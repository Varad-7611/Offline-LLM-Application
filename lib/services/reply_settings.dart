final _greeting = RegExp(
  r'^(?:hi|hello|hey|hiya|howdy|(?:hi|hello|hey) there|good (?:morning|afternoon|evening))[\s.!?,👋️]*$',
  caseSensitive: false,
  unicode: true,
);

Map<String, dynamic> settingsForReply(
  String modelId,
  String userText,
  Map<String, dynamic> preferences,
) {
  if (!modelId.toLowerCase().startsWith('smollm2-') ||
      (preferences['system'] as String).trim().isNotEmpty ||
      !_greeting.hasMatch(userText.trim())) {
    return Map.of(preferences);
  }
  return {
    ...preferences,
    'system':
        'You are a friendly chat assistant. The user just greeted you. '
        'Reply with a brief greeting in one sentence. Let the user choose the topic.',
    'output': (preferences['output'] as int).clamp(1, 32),
  };
}
