abstract interface class ToneRepository {
  List<String> get acceptedReplies;
}

class MockToneRepository implements ToneRepository {
  const MockToneRepository();

  @override
  List<String> get acceptedReplies => const [];
}
