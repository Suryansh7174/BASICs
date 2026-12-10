/// Clearly labelled bounded fill-in writing templates + practical writing tips
/// to help people build confidence drafting emails and letters themselves.
class WritingTemplate {
  const WritingTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.coachingTip,
    required this.defaultRecipient,
    required this.defaultReason,
    required this.defaultDetail,
  });

  final String id;
  final String title;
  final String description;
  final String coachingTip;
  final String defaultRecipient;
  final String defaultReason;
  final String defaultDetail;

  String render({
    required String recipient,
    required String sender,
    required String reason,
    required String detail,
  }) {
    final rec = recipient.trim().isEmpty ? defaultRecipient : recipient.trim();
    final snd = sender.trim().isEmpty ? '[Your Name]' : sender.trim();
    final rsn = reason.trim().isEmpty ? defaultReason : reason.trim();
    final dtl = detail.trim().isEmpty ? defaultDetail : detail.trim();

    switch (id) {
      case 'leave_application':
        return 'To,\n$rec\n\nSubject: Leave Application - $rsn\n\nRespected Sir/Madam,\n\nI am writing to request leave on $dtl due to $rsn. I will complete any missed work upon my return.\n\nThank you for your consideration.\n\nSincerely,\n$snd';
      case 'job_application':
        return 'Subject: Application for $rsn\n\nDear $rec,\n\nI am writing to apply for $rsn. I have worked on $dtl and would value the chance to share my resume and discuss how I can contribute.\n\nThank you for your time.\n\nSincerely,\n$snd';
      case 'meeting_request':
        return 'Subject: Request to meet regarding $rsn\n\nDear $rec,\n\nWould you have 15 minutes available on $dtl to discuss $rsn? Please let me know what time suits your schedule.\n\nBest regards,\n$snd';
      case 'thank_you':
        return 'Subject: Thank you for $rsn\n\nDear $rec,\n\nThank you sincerely for $rsn. Your support with $dtl made a real difference, and I appreciate your time.\n\nWarm regards,\n$snd';
      case 'deadline_extension':
        return 'Subject: Request for extension on $rsn\n\nDear $rec,\n\nI am writing to ask whether I may submit $rsn by $dtl instead of the original due date so I can deliver accurate, complete work.\n\nThank you for considering my request.\n\nSincerely,\n$snd';
      case 'apology_note':
        return 'Subject: Apology regarding $rsn\n\nDear $rec,\n\nPlease accept my sincere apology for $rsn. I take responsibility for what happened, and I am fixing it by $dtl.\n\nThank you for your patience.\n\nSincerely,\n$snd';
      case 'civic_complaint':
        return 'To,\n$rec\n\nSubject: Request to resolve $rsn\n\nRespected Sir/Madam,\n\nI would like to report an issue regarding $rsn at $dtl. Kindly look into this matter and share the expected resolution timeline.\n\nThank you.\n\nSincerely,\n$snd';
      case 'recommendation_request':
        return 'Subject: Request for letter of recommendation ($rsn)\n\nDear $rec,\n\nI am applying for $rsn with a deadline of $dtl. Since I learned closely with you, would you feel comfortable writing a brief recommendation letter for me?\n\nI can share my resume and key points right away if that helps.\n\nBest regards,\n$snd';
      case 'certificate_request':
        return 'To,\n$rec\n\nSubject: Request for $rsn\n\nRespected Sir/Madam,\n\nI kindly request the issuance of $rsn for $dtl. My identification details are enclosed for verification.\n\nThank you for your assistance.\n\nSincerely,\n$snd';
      case 'resignation_notice':
        return 'Subject: Resignation Notice - $snd\n\nDear $rec,\n\nPlease accept this letter as notice of my resignation from $rsn, with my last working day on $dtl.\n\nI am grateful for the experience and will ensure a clean handover of my tasks before I leave.\n\nSincerely,\n$snd';
      case 'short_reply':
        return 'Hi $rec,\n\nSharing a quick update regarding $rsn: $dtl.\n\nPlease let me know if any change is needed.\n\nThanks,\n$snd';
      default:
        return 'Hello $rec,\n\nI am writing regarding $rsn.\n\n$dtl\n\nBest regards,\n$snd';
    }
  }
}

class LocalWritingTemplates {
  static const List<WritingTemplate> all = <WritingTemplate>[
    WritingTemplate(
      id: 'leave_application',
      title: 'Leave Application',
      description: 'School or workplace leave request with editable fields.',
      coachingTip:
          'State exact dates first and keep personal health/family details brief.',
      defaultRecipient: 'The Principal / Class Teacher',
      defaultReason: 'personal/medical reasons',
      defaultDetail: '[Date / Dates]',
    ),
    WritingTemplate(
      id: 'job_application',
      title: 'Job / Internship Email',
      description: 'Concise cover email highlighting role and relevant work.',
      coachingTip:
          'Name the role in the subject line and mention one real project you finished.',
      defaultRecipient: 'Hiring Manager',
      defaultReason: '[Role Title]',
      defaultDetail: '[key project or relevant experience]',
    ),
    WritingTemplate(
      id: 'meeting_request',
      title: 'Meeting Request',
      description: 'Polite scheduling note for teachers, mentors, or offices.',
      coachingTip:
          'Specify how many minutes you need and offer clear date/time options.',
      defaultRecipient: '[Name / Office]',
      defaultReason: '[Topic]',
      defaultDetail: '[Day / Time window]',
    ),
    WritingTemplate(
      id: 'thank_you',
      title: 'Thank-You Note',
      description: 'Clear appreciation message for help, guidance, or referral.',
      coachingTip:
          'Mention one specific action the person took rather than generic praise.',
      defaultRecipient: '[Recipient Name]',
      defaultReason: 'your help and guidance',
      defaultDetail: '[specific advice or support]',
    ),
    WritingTemplate(
      id: 'deadline_extension',
      title: 'Extension Request',
      description: 'Respectful request asking for extra time with a new date.',
      coachingTip:
          'Write before the due date and always propose one realistic new deadline.',
      defaultRecipient: '[Instructor / Manager]',
      defaultReason: '[Assignment / Task Name]',
      defaultDetail: '[Proposed Date]',
    ),
    WritingTemplate(
      id: 'apology_note',
      title: 'Apology & Fix Note',
      description: 'Accountable apology stating next steps directly.',
      coachingTip:
          'Avoid excuses: state what went wrong in one line and the exact fix.',
      defaultRecipient: '[Recipient Name]',
      defaultReason: 'the delay / mix-up',
      defaultDetail: '[concrete next step by date]',
    ),
    WritingTemplate(
      id: 'civic_complaint',
      title: 'Civic / Service Letter',
      description: 'Formal issue report for campus, bank, society, or local office.',
      coachingTip:
          'Include location, reference number, or account ID so staff can act fast.',
      defaultRecipient: 'The Officer-in-Charge',
      defaultReason: '[Issue description]',
      defaultDetail: '[Location / Reference ID]',
    ),
    WritingTemplate(
      id: 'recommendation_request',
      title: 'Recommendation Request',
      description: 'Request a teacher or manager for a reference letter.',
      coachingTip:
          'Ask at least 2 weeks early and state the deadline clearly.',
      defaultRecipient: '[Professor / Manager Name]',
      defaultReason: '[Program / Scholarship / Job]',
      defaultDetail: '[Submission Deadline]',
    ),
    WritingTemplate(
      id: 'certificate_request',
      title: 'Certificate / Bank Letter',
      description: 'Request bonafide certificates, transcripts, or account updates.',
      coachingTip:
          'Keep institutional requests factual and list the ID proof or roll number attached.',
      defaultRecipient: 'The Office / Branch Manager',
      defaultReason: '[Bonafide Certificate / Account Update]',
      defaultDetail: '[Purpose / ID Reference]',
    ),
    WritingTemplate(
      id: 'resignation_notice',
      title: 'Resignation Notice',
      description: 'Professional notice confirming last working day and handover.',
      coachingTip:
          'State your exact final working date and keep the tone calm and positive.',
      defaultRecipient: '[Manager Name]',
      defaultReason: '[Your Role]',
      defaultDetail: '[Last Working Date]',
    ),
    WritingTemplate(
      id: 'short_reply',
      title: 'Short Follow-Up',
      description: 'Concise check-in or status update message.',
      coachingTip:
          'Lead with the current status in the very first sentence.',
      defaultRecipient: '[Name]',
      defaultReason: 'our upcoming task',
      defaultDetail: 'here is the current status',
    ),
    WritingTemplate(
      id: 'formal_request',
      title: 'Formal Inquiry',
      description: 'General polite inquiry letter or email template.',
      coachingTip:
          'Use a descriptive subject line, three short paragraphs, and clear sign-off.',
      defaultRecipient: '[Recipient Name]',
      defaultReason: '[Topic]',
      defaultDetail: 'Could you please confirm the next steps and required details?',
    ),
  ];

  static String? detectTemplateIntent(String query) {
    final lower = query.toLowerCase();
    if (lower.contains('leave application') ||
        lower.contains('leave letter') ||
        lower.contains('sick leave') ||
        RegExp(r'\b(apply|ask|write|draft)\b.*\bleave\b').hasMatch(lower)) {
      return 'leave_application';
    }
    if (lower.contains('resignation')) {
      return 'resignation_notice';
    }
    if (lower.contains('recommendation') ||
        lower.contains('reference letter')) {
      return 'recommendation_request';
    }
    if (lower.contains('bonafide') ||
        lower.contains('transfer certificate') ||
        lower.contains('character certificate') ||
        lower.contains('bank manager') ||
        lower.contains('certificate request')) {
      return 'certificate_request';
    }
    if (lower.contains('job application') ||
        lower.contains('internship email') ||
        lower.contains('cover email') ||
        lower.contains('cover letter')) {
      return 'job_application';
    }
    if (lower.contains('meeting request') ||
        lower.contains('schedule a meeting') ||
        lower.contains('appointment letter')) {
      return 'meeting_request';
    }
    if (lower.contains('thank you note') ||
        lower.contains('thank-you letter') ||
        lower.contains('thank you email')) {
      return 'thank_you';
    }
    if (lower.contains('extension request') ||
        lower.contains('deadline extension')) {
      return 'deadline_extension';
    }
    if (lower.contains('apology letter') ||
        lower.contains('apology note') ||
        lower.contains('apology email')) {
      return 'apology_note';
    }
    if (lower.contains('complaint letter') ||
        lower.contains('civic complaint')) {
      return 'civic_complaint';
    }
    if (lower.contains('follow up') ||
        lower.contains('follow-up') ||
        lower.contains('short message') ||
        lower.contains('reply template')) {
      return 'short_reply';
    }
    if (lower.contains('writing template') ||
        lower.contains('letter template') ||
        lower.contains('email template') ||
        lower.contains('formal email') ||
        lower.contains('formal letter') ||
        lower.contains('draft a note') ||
        RegExp(r'\b(?:write|draft|compose)\s+(?:a|an)\s+(?:\w+\s+){0,2}(?:email|letter|application)\b')
            .hasMatch(lower)) {
      return 'formal_request';
    }
    return null;
  }
}
