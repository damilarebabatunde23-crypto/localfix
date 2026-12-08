import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../localization/app_settings.dart';
import 'user_profile_sheet.dart';

/// Shows a Facebook-style threaded comments modal where users can post top-level
/// comments AND reply directly underneath any comment (nested replies).
void showThreadedCommentsSheet({
  required BuildContext context,
  required String title,
  required Future<List<Map<String, dynamic>>> Function() onFetch,
  required Future<Map<String, dynamic>> Function(String text, int? parentId) onSubmit,
  required void Function(int newTotalCount) onCountChanged,
}) {
  final isDark = AppSettings().isDarkMode;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBg(isDark),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _ThreadedCommentsBody(
      title: title,
      isDark: isDark,
      onFetch: onFetch,
      onSubmit: onSubmit,
      onCountChanged: onCountChanged,
    ),
  );
}

class _ThreadedCommentsBody extends StatefulWidget {
  final String title;
  final bool isDark;
  final Future<List<Map<String, dynamic>>> Function() onFetch;
  final Future<Map<String, dynamic>> Function(String text, int? parentId) onSubmit;
  final void Function(int newTotalCount) onCountChanged;

  const _ThreadedCommentsBody({
    required this.title,
    required this.isDark,
    required this.onFetch,
    required this.onSubmit,
    required this.onCountChanged,
  });

  @override
  State<_ThreadedCommentsBody> createState() => _ThreadedCommentsBodyState();
}

class _ThreadedCommentsBodyState extends State<_ThreadedCommentsBody> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final AppSettings _settings = AppSettings();

  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  bool _sending = false;
  int? _replyingToParentId;
  String? _replyingToAuthor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await widget.onFetch();
    if (!mounted) return;
    setState(() {
      _comments = list;
      _loading = false;
    });
  }

  void _startReply({required int parentId, required String authorName, bool mentionInBox = false}) {
    setState(() {
      _replyingToParentId = parentId;
      _replyingToAuthor = authorName;
    });
    if (mentionInBox) {
      final mention = '@$authorName ';
      _ctrl.text = mention;
      _ctrl.selection = TextSelection.fromPosition(TextPosition(offset: mention.length));
    }
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyingToParentId = null;
      _replyingToAuthor = null;
    });
  }

  Future<void> _handleSend() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    final res = await widget.onSubmit(text, _replyingToParentId);
    if (!mounted) return;
    setState(() => _sending = false);

    if (res['success'] == true && res['comment'] is Map<String, dynamic>) {
      _ctrl.clear();
      setState(() {
        _comments.add(res['comment'] as Map<String, dynamic>);
        _replyingToParentId = null;
        _replyingToAuthor = null;
      });
      final total = (res['comments_count'] as num?)?.toInt() ?? _comments.length;
      widget.onCountChanged(total);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;

    // Group comments into top-level comments + nested replies under each parent
    final List<Map<String, dynamic>> topLevel = [];
    final Map<int, List<Map<String, dynamic>>> repliesMap = {};

    for (final c in _comments) {
      final parentVal = c['parent'];
      final int? parentId = parentVal is num ? parentVal.toInt() : int.tryParse('${parentVal ?? ''}');
      if (parentId == null) {
        topLevel.add(c);
      } else {
        repliesMap.putIfAbsent(parentId, () => []).add(c);
      }
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 14,
        left: 16,
        right: 16,
        top: 12,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.78),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderCol(isDark),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${widget.title} (${_comments.length})',
              style: TextStyle(
                color: AppColors.textPrimaryCol(isDark),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    )
                  : topLevel.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No comments yet. Be the first to comment!',
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: topLevel.length,
                          itemBuilder: (_, idx) {
                            final c = topLevel[idx];
                            final int commentId = (c['id'] as num?)?.toInt() ?? 0;
                            final replies = repliesMap[commentId] ?? const [];
                            return _buildCommentThread(c, commentId, replies, isDark);
                          },
                        ),
            ),
            Divider(color: AppColors.dividerCol(isDark)),
            if (_replyingToAuthor != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.reply_rounded, color: AppColors.primaryAccent, size: 15),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Replying to $_replyingToAuthor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _cancelReply,
                      child: const Icon(Icons.close_rounded, color: AppColors.primaryAccent, size: 16),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    _settings.userInitials,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: TextField(
                      controller: _ctrl,
                      focusNode: _focusNode,
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: _replyingToAuthor != null
                            ? 'Write a reply to $_replyingToAuthor...'
                            : 'Write a comment...',
                        hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _handleSend(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, color: AppColors.primaryAccent, size: 22),
                  onPressed: _handleSend,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentThread(
    Map<String, dynamic> c,
    int commentId,
    List<Map<String, dynamic>> replies,
    bool isDark,
  ) {
    final author = (c['author_name'] ?? 'Member').toString();
    final authorEmail = (c['author_email'] ?? '').toString();
    final body = (c['text'] ?? '').toString();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top-level comment bubble (tap avatar to view commenter's profile!)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => UserProfileSheet.show(
                  context,
                  name: author,
                  email: authorEmail,
                ),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    author.isNotEmpty ? author[0].toUpperCase() : 'U',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            author,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            body,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 10, top: 4),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _startReply(parentId: commentId, authorName: author),
                            child: const Text(
                              'Reply',
                              style: TextStyle(
                                color: AppColors.primaryAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (replies.isNotEmpty) ...[
                            const SizedBox(width: 12),
                            Text(
                              '${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}',
                              style: TextStyle(
                                color: AppColors.textSecondaryCol(isDark),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Nested replies indented underneath the parent comment
          if (replies.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(left: 24, top: 6),
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: AppColors.primaryAccent.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: replies.map((r) {
                  final rAuthor = (r['author_name'] ?? 'Member').toString();
                  final rBody = (r['text'] ?? '').toString();
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: AppColors.primaryAccent,
                          child: Text(
                            rAuthor.isNotEmpty ? rAuthor[0].toUpperCase() : 'U',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: AppColors.inputBg(isDark),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rAuthor,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryCol(isDark),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      rBody,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryCol(isDark),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 8, top: 3),
                                child: GestureDetector(
                                  onTap: () => _startReply(
                                    parentId: commentId,
                                    authorName: rAuthor,
                                    mentionInBox: true,
                                  ),
                                  child: const Text(
                                    'Reply',
                                    style: TextStyle(
                                      color: AppColors.primaryAccent,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
