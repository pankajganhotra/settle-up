import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class UserAvatar extends StatelessWidget {
  final String initials;
  final String? photoUrl;
  final double size;

  const UserAvatar({
    super.key,
    required this.initials,
    this.photoUrl,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.surface,
        image: photoUrl != null
            ? DecorationImage(image: NetworkImage(photoUrl!), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: photoUrl == null
          ? Text(initials,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: size * 0.32,
                fontWeight: FontWeight.w600,
              ))
          : null,
    );
  }
}
