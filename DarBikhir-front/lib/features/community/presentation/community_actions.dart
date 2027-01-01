import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/config/web_link.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/text_prompt_dialog.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../data/community_repository.dart';

/// Refusals of the server that a member can meet here, in French.
const _refusals = {
  'The moderators closed the comments of this post':
      'Les commentaires de cette publication sont fermés.',
  'You cannot answer this member': 'Vous ne pouvez pas répondre à ce membre.',
  'This discussion is too deep, answer a comment above':
      'Cette discussion est trop longue. Répondez à un commentaire plus haut.',
  'A community cannot have more than 3 pinned posts':
      'Une communauté a au maximum 3 publications épinglées.',
  'A moderator cannot be banned, remove the role first':
      'Retirez d’abord le rôle de modérateur à ce membre.',
  'Only an administrator can dismiss a fraud report':
      'Seul un administrateur peut classer un signalement de fraude. '
          'Vous pouvez masquer le contenu.',
  'Only the creator of the community can remove a moderator':
      'Seule la personne qui a créé la communauté peut retirer un modérateur.',
  'Moderators cannot judge their own content':
      'Vous ne pouvez pas juger votre propre contenu.',
  'An administrator must decide about this content':
      'Un administrateur doit décider pour ce contenu.',
  'Only a member of the community can become a moderator':
      'Seul un membre de la communauté peut devenir modérateur.',
  'The link must be a complete http or https address':
      'Le lien doit être une adresse complète, qui commence par https://',
  'Name must contain at least 3 letters or digits':
      'Le nom doit contenir au moins 3 lettres ou chiffres.',
};

String communityErrorMessage(AppException e) =>
    _refusals[e.message] ?? e.message;

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

/// Runs a change, then shows its error or [done]. Returns false when it failed or when the screen is gone.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  String? error;
  try {
    await action();
  } on AppException catch (e) {
    error = communityErrorMessage(e);
  } catch (_) {
    error = 'Une erreur inattendue est survenue.';
  }
  if (!context.mounted) return false;
  final message = error ?? done;
  if (message != null) {
    showMessage(context, message);
  }
  return error == null;
}

Future<void> copyLink(BuildContext context, String link) => runAction(
      context,
      () => Clipboard.setData(ClipboardData(text: link)),
      done: 'Lien copié.',
    );

Future<void> sharePost(BuildContext context, String postId) =>
    copyLink(context, webLink(AppRoutes.post(postId)));

/// Shows the whole address before anything else, since a link can be a trap.
Future<void> showLink(BuildContext context, String link) => showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lien ajouté par un membre'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(link),
            const SizedBox(height: 12),
            const Text(
              'Vérifiez l’adresse avant de l’ouvrir. N’y saisissez jamais '
              'votre mot de passe DarBikhir.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              copyLink(context, link);
            },
            child: const Text('Copier le lien'),
          ),
        ],
      ),
    );

const startCommunityLabel = 'Créer une communauté';

/// The same creation screen for every button. A visitor signs in first, then arrives on it.
Future<void> startCommunity(
  BuildContext context,
  AuthController authController,
) async {
  if (requireSignIn(
    context,
    authController,
    'Connectez-vous pour créer une communauté.',
    next: AppRoutes.newCommunity,
  )) {
    await context.push(AppRoutes.newCommunity);
  }
}

/// Returns true once the member is blocked.
Future<bool> blockMember(
  BuildContext context, {
  required AuthController authController,
  required CommunityRepository repository,
  required String memberId,
  required String name,
}) async {
  if (!requireSignIn(
    context,
    authController,
    'Connectez-vous pour bloquer un membre.',
  )) {
    return false;
  }
  final confirmed = await confirmAction(
    context,
    title: 'Bloquer $name ?',
    message: 'Vous ne verrez plus ses publications ni ses commentaires, et ce '
        'membre ne pourra plus vous répondre. Vous pourrez annuler.',
    action: 'Bloquer',
  );
  if (!confirmed || !context.mounted) return false;
  return runAction(
    context,
    () => repository.setBlocked(memberId, blocked: true),
    done: 'Membre bloqué.',
  );
}

/// For moderators. Returns true once the member is banned.
Future<bool> banMember(
  BuildContext context, {
  required CommunityRepository repository,
  required String slug,
  required String memberId,
  required String name,
}) async {
  final reason = await askForText(
    context,
    title: 'Exclure $name ?',
    message: 'Ce membre ne pourra plus publier, commenter ni voter dans cette '
        'communauté. Vous pourrez annuler.',
    label: 'Motif de l’exclusion',
    action: 'Exclure',
  );
  if (reason == null || !context.mounted) return false;
  return runAction(
    context,
    () => repository.ban(slug, memberId, reason),
    done: 'Membre exclu.',
  );
}
