import 'package:material_ui/material_ui.dart';

const _coins = [Color(0xFF16806A), Color(0xFFB8572A), Color(0xFF7A4CC2), Color(0xFF2F6FB3), Color(0xFFA8456B), Color(0xFF8A6A12)];

/// Stable colour per person (white text is >= 4.5:1 on every coin).
Color coinColor(String key) => _coins[key.codeUnits.fold<int>(0, (a, b) => a + b) % _coins.length];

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
        color: coinColor(initials),
        image: photoUrl != null
            ? DecorationImage(image: NetworkImage(photoUrl!), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: photoUrl == null
          ? Text(initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w600,
              ))
          : null,
    );
  }
}
