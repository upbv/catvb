import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
// ignore: deprecated_member_use
import 'package:window_manager/legacy.dart';

import '../core/palette.dart';
import 'frosted.dart';

/// The draggable title bar that sits above the content area.
///
/// There are no traffic lights: the window is frameless and the whole bar
/// acts as a drag handle, so corner buttons would only be decoration.
class TitleBar extends StatelessWidget {
  const TitleBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.height = 44,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FrostedSurface(
      opacity: isDark ? 0.62 : 0.66,
      borderColor: isDark ? Palette.darkHairline : Palette.hairline,
      child: SizedBox(
        height: height,
        // DragToMoveArea lets the user drag the frameless window around.
        child: DragToMoveArea(
          child: Row(
            children: [
              const SizedBox(width: Space.lg),
              if (leading != null) ...[
                leading!,
                const SizedBox(width: Space.md),
              ],
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(fontSize: 13),
              ),
              if (subtitle != null) ...[
                const SizedBox(width: Space.sm),
                Text(subtitle!, style: theme.textTheme.bodySmall),
              ],
              const Spacer(),
              ...actions,
              const SizedBox(width: Space.sm),
              const _WindowButtons(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The vertical navigation rail on the left of the window.
///
/// It collapses to a narrow icon strip so the content gets more room.
class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.collapsed,
    required this.onToggle,
    this.footer,
    this.width = Space.sidebarWidth,
    this.collapsedWidth = 58,
  });

  final List<SidebarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool collapsed;
  final VoidCallback onToggle;
  final Widget? footer;
  final double width;
  final double collapsedWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FrostedSurface(
      opacity: isDark ? 0.52 : 0.55,
      borderColor: isDark ? Palette.darkHairline : Palette.hairline,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: collapsed ? collapsedWidth : width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.sm),
            for (var index = 0; index < items.length; index++)
              _SidebarTile(
                item: items[index],
                selected: index == selectedIndex,
                collapsed: collapsed,
                onTap: () => onSelect(index),
              ),
            const Spacer(),
            if (footer != null && !collapsed)
              Padding(
                padding: const EdgeInsets.all(Space.md),
                child: footer,
              ),
            const SizedBox(height: Space.sm),
            _CollapseButton(collapsed: collapsed, onToggle: onToggle),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
  }
}

/// One entry in the sidebar.
class SidebarItem {
  const SidebarItem({
    required this.label,
    required this.icon,
    this.badge,
  });

  final String label;
  final IconData icon;
  final String? badge;
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final SidebarItem item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: 1,
      ),
      child: Tooltip(
        message: collapsed ? item.label : '',
        waitDuration: const Duration(milliseconds: 400),
        child: Material(
          color: selected
              ? (isDark ? Palette.darkSurfaceAlt : Palette.lichen)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(Space.rSm),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(Space.rSm),
            hoverColor:
                (isDark ? Colors.white : Palette.ink).withValues(alpha: 0.05),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: collapsed ? 0 : Space.md,
                vertical: 8,
              ),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  Icon(
                    item.icon,
                    size: 16,
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.textTheme.bodyMedium?.color,
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Text(
                        item.label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: selected
                              ? theme.textTheme.titleSmall?.color
                              : theme.textTheme.bodyMedium?.color,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (item.badge != null)
                      Text(
                        item.badge!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.textTheme.bodySmall?.color,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapseButton extends StatelessWidget {
  const _CollapseButton({required this.collapsed, required this.onToggle});

  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(Space.rSm),
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(Space.rSm),
          hoverColor:
              (theme.brightness == Brightness.dark ? Colors.white : Palette.ink)
                  .withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(
                  collapsed
                      ? LucideIcons.panelLeftOpen
                      : LucideIcons.panelLeftClose,
                  size: 15,
                  color: theme.textTheme.bodySmall?.color,
                ),
                if (!collapsed) ...[
                  const SizedBox(width: Space.md),
                  Text('收起', style: theme.textTheme.labelMedium),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// Minimize, maximize and close buttons for the frameless window.
class _WindowButtons extends StatelessWidget {
  const _WindowButtons();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.textTheme.bodySmall?.color ?? Palette.inkSoft;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WindowButton(
          icon: LucideIcons.minus,
          tooltip: '最小化',
          color: color,
          onPressed: windowManager.minimize,
        ),
        _WindowButton(
          icon: LucideIcons.square,
          tooltip: '最大化',
          color: color,
          onPressed: () async {
            if (await windowManager.isMaximized()) {
              await windowManager.unmaximize();
            } else {
              await windowManager.maximize();
            }
          },
        ),
        _WindowButton(
          icon: LucideIcons.x,
          tooltip: '关闭',
          color: Palette.rust,
          onPressed: windowManager.close,
        ),
      ],
    );
  }
}

class _WindowButton extends StatelessWidget {
  const _WindowButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 450),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(Space.rSm),
        hoverColor: color.withValues(alpha: 0.12),
        child: SizedBox(
          width: 34,
          height: 26,
          child: Icon(icon, size: 13, color: color),
        ),
      ),
    );
  }
}
