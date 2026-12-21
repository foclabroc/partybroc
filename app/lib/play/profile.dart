import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/avatar.dart';
import 'camera/selfie.dart';

/// Profil du joueur, gardé sur son téléphone pour la prochaine soirée.
class Profile {
  Profile({this.name = '', String? emoji, int? color, this.photo})
      : emoji = emoji ?? Pb.emojis[DateTime.now().millisecond % Pb.emojis.length],
        color = color ?? DateTime.now().microsecond % Pb.playerColors.length;

  String name;
  String emoji;
  int color;
  Uint8List? photo; // JPEG 192×192 déjà prêt à envoyer

  static Future<Profile> load(SharedPreferences p) async {
    final b64 = p.getString('p_photo');
    return Profile(
      name: p.getString('p_name') ?? '',
      emoji: p.getString('p_emoji'),
      color: p.getInt('p_color'),
      photo: b64 == null ? null : base64Decode(b64),
    );
  }

  Future<void> save(SharedPreferences p) async {
    await p.setString('p_name', name);
    await p.setString('p_emoji', emoji);
    await p.setInt('p_color', color);
    if (photo == null) {
      await p.remove('p_photo');
    } else {
      await p.setString('p_photo', base64Encode(photo!));
    }
  }

  Map<String, dynamic> toMessage() => {
        'name': name.trim(),
        'emoji': emoji,
        'color': color,
        'photo': photo == null ? '' : base64Encode(photo!),
      };

  Profile copy() => Profile(name: name, emoji: emoji, color: color, photo: photo);
}

/// Sur le web : selfie pris DANS la page. Jamais l'appli photo du téléphone : sur Android,
/// le navigateur est souvent fermé pendant qu'elle est ouverte et la page revient vide.
/// Lève SelfieUnavailable (avec un message clair) si la caméra n'est pas utilisable.
/// Dans l'appli Android (téléphone) : l'appareil photo d'Android, caméra de face.
Future<Uint8List?> takeProfileSelfie(BuildContext context) async {
  if (!kIsWeb) return pickProfilePhoto(ImageSource.camera);
  final bytes = await takeSelfie(context);
  return bytes == null ? null : squarePhoto(bytes);
}

/// Prend une photo (ou la choisit), la recadre en carré et la réduit à 192 px.
Future<Uint8List?> pickProfilePhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 480,
    maxHeight: 480,
    imageQuality: 90,
    preferredCameraDevice: CameraDevice.front,
  );
  if (file == null) return null;
  return squarePhoto(await file.readAsBytes());
}

/// Recadre en carré centré et réduit à 192 px (JPEG ~10 Ko)
Uint8List squarePhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw Exception('Image illisible');
  final square = img.copyResizeCropSquare(img.bakeOrientation(decoded), size: 192);
  return Uint8List.fromList(img.encodeJpg(square, quality: 80));
}

/// Formulaire pseudo + photo (ou emoji) + couleur.
class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.profile, required this.onChanged});
  final Profile profile;
  final VoidCallback onChanged;

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late final _name = TextEditingController(text: widget.profile.name);
  bool _busy = false;

  Profile get p => widget.profile;

  Future<void> _pick(ImageSource src) async {
    setState(() => _busy = true);
    try {
      final bytes = src == ImageSource.camera ? await takeProfileSelfie(context) : await pickProfilePhoto(src);
      if (bytes != null) p.photo = bytes;
    } on SelfieUnavailable catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.reason), duration: const Duration(seconds: 6)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de lire cette photo')));
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onChanged();
  }

  void _set(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Style « Clair » (maquette C) : avatar + pseudo, Selfie / Galerie / Emoji, emojis, couleur
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Stack(alignment: Alignment.center, children: [
          PbAvatar(size: 84, emoji: p.emoji, color: p.color, photoBytes: p.photo, light: true),
          if (_busy) const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(color: Lt.pink)),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ton pseudo', style: Lt.t(14, weight: 600, color: Lt.muted)),
            const SizedBox(height: 6),
            TextField(
              controller: _name,
              maxLength: 16,
              textCapitalization: TextCapitalization.sentences,
              style: Lt.t(22, weight: 600),
              decoration: const InputDecoration(hintText: 'Ex : Foc', counterText: ''),
              onChanged: (v) {
                p.name = v;
                widget.onChanged();
              },
            ),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _PickButton(icon: Icons.photo_camera_rounded, label: 'Selfie', onTap: _busy ? null : () => _pick(ImageSource.camera))),
        const SizedBox(width: 8),
        Expanded(child: _PickButton(icon: Icons.photo_library_rounded, label: 'Galerie', onTap: _busy ? null : () => _pick(ImageSource.gallery))),
        const SizedBox(width: 8),
        // Emoji : enlève la photo
        Expanded(
          child: _PickButton(
            icon: Icons.emoji_emotions_rounded,
            label: 'Emoji',
            selected: p.photo == null,
            onTap: p.photo == null ? null : () => _set(() => p.photo = null),
          ),
        ),
      ]),
      if (p.photo == null) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 4, runSpacing: 4, alignment: WrapAlignment.center, children: [
          for (final e in Pb.emojis)
            GestureDetector(
              onTap: () => _set(() => p.emoji = e),
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.emoji == e ? Lt.pinkSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.emoji == e ? Lt.pink : Colors.transparent, width: 2),
                ),
                child: Text(e, style: const TextStyle(fontSize: 25)),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 14),
      Text('Ta couleur', style: Lt.t(14, weight: 600, color: Lt.muted)),
      const SizedBox(height: 8),
      Wrap(spacing: 9, runSpacing: 9, children: [
        for (var i = 0; i < Pb.playerColors.length; i++)
          GestureDetector(
            onTap: () => _set(() => p.color = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Pb.playerColor(i),
                shape: BoxShape.circle,
                border: Border.all(color: p.color == i ? Lt.ink : Colors.transparent, width: 3),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// Bouton Selfie / Galerie / Emoji (icône au-dessus du texte : tient à 3 sur un petit écran)
class _PickButton extends StatelessWidget {
  const _PickButton({required this.icon, required this.label, required this.onTap, this.selected = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : Lt.ink;
    return Material(
      color: selected ? Lt.ink : Lt.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? Lt.ink : Lt.line, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: fg, size: 24),
            const SizedBox(height: 2),
            Text(label, style: Lt.t(15, weight: 600, color: fg)),
          ]),
        ),
      ),
    );
  }
}
