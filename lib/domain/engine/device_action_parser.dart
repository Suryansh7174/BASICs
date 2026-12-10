import '../models/routing_outcome.dart';

/// Deterministic parser for safe, user-confirmed phone automations:
/// - Clock timers & alarms (opens Android Clock prefilled, never silently fires)
/// - Calendar events (opens Calendar editor prefilled)
/// - Saving explicit user-provided personal facts to encrypted vault
class DeviceActionParser {
  static DeviceActionProposal? tryParse(String rawQuery) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return null;

    // 1. Timer: "set a timer for 10 minutes", "timer 45 seconds", "start 1 hour timer"
    final timerMatch = RegExp(
      r'^(?:please\s+)?(?:set|start|create)\s+(?:a\s+)?timer(?:\s+for)?\s+(\d+)\s*(s|sec|secs|seconds?|m|min|mins|minutes?|h|hr|hrs|hours?)\b(?:\s+(?:for|called|named)\s+(.+))?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    final timerAltMatch = timerMatch ??
        RegExp(
          r'^(?:please\s+)?(?:set|start|create)\s+(?:a\s+)?(\d+)\s*(s|sec|secs|seconds?|m|min|mins|minutes?|h|hr|hrs|hours?)\s+timer(?:\s+(?:for|called|named)\s+(.+))?$',
          caseSensitive: false,
        ).firstMatch(trimmed);

    if (timerAltMatch != null) {
      final qty = int.tryParse(timerAltMatch.group(1)!) ?? 0;
      final unit = timerAltMatch.group(2)!.toLowerCase();
      final label = timerAltMatch.group(3)?.trim();
      if (qty > 0 && qty <= 1440) {
        final mult = unit.startsWith('h')
            ? 3600
            : (unit.startsWith('m') ? 60 : 1);
        final secs = (qty * mult).clamp(1, 86400);
        final readable = unit.startsWith('h')
            ? '$qty hr'
            : (unit.startsWith('m') ? '$qty min' : '$qty sec');
        return DeviceActionProposal(
          type: DeviceActionType.setTimer,
          buttonLabel: 'Open Clock & set $readable timer',
          summary: label != null && label.isNotEmpty
              ? 'Ready to set a $readable timer labeled "$label" in Android Clock.'
              : 'Ready to set a $readable timer in Android Clock.',
          seconds: secs,
          title: (label != null && label.isNotEmpty) ? label : 'BASICs Timer',
        );
      }
    }

    // 2. Alarm: "set an alarm for 6:30 am", "alarm at 7 am", "wake me up at 18:15"
    final alarmMatch = RegExp(
      r'^(?:please\s+)?(?:(?:set|create)\s+(?:an\s+)?alarm\s+(?:for|at)|wake\s+me\s+up\s+at)\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?(?:\s+(?:to|for|labeled)\s+(.+))?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (alarmMatch != null) {
      var hour = int.tryParse(alarmMatch.group(1)!) ?? -1;
      final minute = int.tryParse(alarmMatch.group(2) ?? '0') ?? 0;
      final meridiem = alarmMatch.group(3)?.toLowerCase();
      final label = alarmMatch.group(4)?.trim();

      if (meridiem == 'am' && hour == 12) hour = 0;
      if (meridiem == 'pm' && hour >= 1 && hour < 12) hour += 12;

      if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
        final hh = hour.toString().padLeft(2, '0');
        final mm = minute.toString().padLeft(2, '0');
        return DeviceActionProposal(
          type: DeviceActionType.setAlarm,
          buttonLabel: 'Open Clock & set $hh:$mm alarm',
          summary: label != null && label.isNotEmpty
              ? 'Ready to open Android Clock with an alarm at $hh:$mm ($label).'
              : 'Ready to open Android Clock with an alarm at $hh:$mm.',
          hour: hour,
          minute: minute,
          title: (label != null && label.isNotEmpty) ? label : 'BASICs Alarm',
        );
      }
    }

    // 3. Calendar event: "add calendar event Exam prep", "create event Doctor visit"
    final calMatch = RegExp(
      r'^(?:please\s+)?(?:add|create|schedule)\s+(?:a\s+)?(?:calendar\s+event|event|reminder\s+in\s+calendar)\s*(?::|for|called|named)?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (calMatch != null) {
      final title = calMatch.group(1)!.trim();
      if (title.length >= 2) {
        return DeviceActionProposal(
          type: DeviceActionType.createCalendarEvent,
          buttonLabel: 'Open Calendar & add event',
          summary: 'Ready to open Calendar with event title "$title".',
          title: title,
        );
      }
    }

    // 4. Remember / save personal fact: "remember my blood group is O+", "save my roll number: 24CS102"
    final saveFactMatch = RegExp(
      r'^(?:please\s+)?(?:remember|save)\s+my\s+([a-zA-Z0-9 ]{2,28}?)\s*(?:\bis\b|\bas\b|:|=)\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (saveFactMatch != null) {
      final rawLabel = saveFactMatch.group(1)!.trim();
      final val = saveFactMatch.group(2)!.trim();
      if (rawLabel.length >= 2 && val.isNotEmpty) {
        final cleanLabel = rawLabel[0].toUpperCase() + rawLabel.substring(1);
        return DeviceActionProposal(
          type: DeviceActionType.savePersonalFact,
          buttonLabel: 'Save to Saved facts',
          summary: 'Save "$cleanLabel: $val" in your encrypted on-device vault.',
          factLabel: cleanLabel,
          factValue: val,
        );
      }
    }

    return null;
  }
}
