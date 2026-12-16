class CallDurationPolicy {
  const CallDurationPolicy._();

  static const maximumDuration = Duration(hours: 3);
  static const maximumDurationSeconds = 10800;

  static int elapsedSeconds(DateTime acceptedAt, DateTime now) {
    return now
        .toUtc()
        .difference(acceptedAt.toUtc())
        .inSeconds
        .clamp(0, maximumDurationSeconds)
        .toInt();
  }

  static Duration remaining(DateTime acceptedAt, DateTime now) {
    final remaining = acceptedAt
        .toUtc()
        .add(maximumDuration)
        .difference(now.toUtc());
    return remaining.isNegative ? Duration.zero : remaining;
  }
}
