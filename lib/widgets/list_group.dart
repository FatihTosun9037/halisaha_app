import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Gruplu liste satırı. Aynı listedeki satırlar tek bir yüzey gibi görünür:
/// ilk satırın üst köşeleri, son satırın alt köşeleri yuvarlaktır; aradaki
/// satırlar ince, içeriden başlayan bir çizgiyle ayrılır. Tembel listelerde
/// (ListView.builder) her satır kendi konumunu bildiği için doğrudan kullanılır.
class GroupedRow extends StatelessWidget {
  const GroupedRow({
    super.key,
    required this.index,
    required this.count,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.dividerIndent = 76,
  });

  final int index;
  final int count;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// Ayraç çizgisinin soldan başladığı yer; genelde görselin sağı.
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final first = index == 0;
    final last = index >= count - 1;
    const r = Radius.circular(AppTheme.radius);
    final radius = BorderRadius.vertical(
      top: first ? r : Radius.zero,
      bottom: last ? r : Radius.zero,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 16 : 0),
      child: Material(
        color: palette.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: palette.mint.withValues(alpha: 0.08),
          highlightColor: palette.mint.withValues(alpha: 0.05),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: padding, child: child),
              if (!last)
                Padding(
                  padding: EdgeInsets.only(left: dividerIndent),
                  child: Container(height: 1, color: palette.line),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liste satırı içeriği: görsel | başlık, alt satır, ek bilgi | sağ değer.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.caption,
    this.trailing,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 14)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium,
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
              ],
              if (caption != null) ...[const SizedBox(height: 6), caption!],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// Oyuncu avatarı. Fotoğraf yoksa ya da açılamazsa ismin baş harfleri,
/// isme göre sabit seçilen koyu bir forma renginde gösterilir.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    required this.name,
    this.url,
    this.size = 44,
  });

  final String name;
  final String? url;
  final double size;

  // Beyaz yazıyı taşıyan koyu forma renkleri.
  static const _kits = [
    Color(0xFF2443B0),
    Color(0xFF0E7A55),
    Color(0xFF6A3FB0),
    Color(0xFFB0452A),
    Color(0xFF1F6F8B),
    Color(0xFF8A5A1F),
  ];

  static String initialsOf(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    String first(String s) => s.characters.first.toUpperCase();
    if (parts.length == 1) return first(parts.first);
    return first(parts.first) + first(parts.last);
  }

  @override
  Widget build(BuildContext context) {
    final kit = _kits[name.hashCode.abs() % _kits.length];
    final initials = Center(
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontFamily: AppTheme.displayFont,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
          height: 1,
          color: Colors.white,
        ),
      ),
    );
    final image = url == null || url!.trim().isEmpty
        ? null
        : Image.network(
            url!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => initials,
          );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: kit, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: image ?? initials,
    );
  }
}

/// Yıldız ve puan. Puan yoksa "Yeni".
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasRating = rating > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          hasRating ? Icons.star_rounded : Icons.star_outline_rounded,
          size: 16,
          color: hasRating ? palette.gold : palette.muted,
        ),
        const SizedBox(width: 3),
        Text(
          hasRating ? rating.toStringAsFixed(1) : 'Yeni',
          style: TextStyle(
            fontFamily: AppTheme.bodyFont,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: hasRating ? palette.text : palette.muted,
          ),
        ),
      ],
    );
  }
}

/// Küçük bilgi parçalarını aralarında nokta ile yan yana dizer.
class MetaLine extends StatelessWidget {
  const MetaLine({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 3,
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: context.palette.muted,
        shape: BoxShape.circle,
      ),
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) dot,
          children[i],
        ],
      ],
    );
  }
}

/// Küçük metin parçası (MetaLine içinde).
class MetaText extends StatelessWidget {
  const MetaText(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: AppTheme.bodyFont,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: color ?? context.palette.muted,
      ),
    );
  }
}

/// Sağda duran öne çıkan değer: skorbord yazısıyla sayı, altında küçük birim.
class ValueBlock extends StatelessWidget {
  const ValueBlock({
    super.key,
    required this.value,
    this.unit,
    this.color,
  });

  final String value;
  final String? unit;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value,
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.05,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color ?? palette.text,
          ),
        ),
        if (unit != null)
          Text(
            unit!,
            style: TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: 12,
              color: palette.muted,
            ),
          ),
      ],
    );
  }
}
