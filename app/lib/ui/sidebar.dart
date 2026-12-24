import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../library.dart';
import '../theme.dart';
import 'nav.dart';
import 'pages.dart';
import 'about_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

void goHome() => AppNav.root('home', const HomePage());
void goSearch() => AppNav.root('search', const SearchPage());
void goLibrary() => AppNav.root('library', const LibraryPage());

/// Abre Ajustes; si ya están abiertos, los cierra y vuelve a donde estabas.
void goSettings() =>
    AppNav.toggleOverlaySection('settings', const SettingsPage());

/// Abre "Acerca de" (se cierra igual, volviendo a pulsarlo o con Atrás).
void goAbout() => AppNav.toggleOverlaySection('about', const AboutPage());

/// Barra lateral: navegación + biblioteca. [compact] = solo iconos/portadas.
class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.compact, this.panels = true});
  final bool compact;

  /// true = dos paneles redondeados; false = una columna lisa (Clásica).
  final bool panels;

  @override
  Widget build(BuildContext context) {
    final nav = _NavCard(compact: compact);
    final lib = _LibraryCard(compact: compact);
    if (!panels) {
      return Container(
        color: context.pal.surface,
        child: Column(
          children: [
            nav,
            Divider(height: 1, color: context.pal.divider),
            Expanded(child: lib),
          ],
        ),
      );
    }
    return Column(
      children: [
        Panel(child: nav),
        const SizedBox(height: 8),
        Expanded(child: Panel(child: lib)),
      ],
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppNav.section,
      builder: (context, section, _) => Padding(
        padding: EdgeInsets.symmetric(
          vertical: 8,
          horizontal: compact ? 8 : 12,
        ),
        child: Column(
          children: [
            _NavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Inicio',
              active: section == 'home',
              compact: compact,
              onTap: goHome,
            ),
            _NavItem(
              icon: Icons.search_rounded,
              activeIcon: Icons.manage_search_rounded,
              label: 'Explorar',
              active: section == 'search',
              compact: compact,
              onTap: () {
                AppNav.searchQuery.value = '';
                goSearch();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.compact,
    required this.onTap,
  });
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final color = active ? pal.text : pal.textMuted;
    final child = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: 10,
          horizontal: compact ? 0 : 12,
        ),
        child: Row(
          mainAxisAlignment: compact
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            Icon(active ? activeIcon : icon, color: color, size: 26),
            if (!compact) ...[
              const SizedBox(width: 18),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return compact ? Tooltip(message: label, child: child) : child;
  }
}

class _LibraryCard extends StatefulWidget {
  const _LibraryCard({required this.compact});
  final bool compact;
  @override
  State<_LibraryCard> createState() => _LibraryCardState();
}

class _LibraryCardState extends State<_LibraryCard> {
  bool _searching = false;
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryStore>();
    final pal = context.pal;
    final items = lib.visible;
    final compact = widget.compact;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 8 : 20,
            12,
            compact ? 8 : 10,
            4,
          ),
          child: Row(
            mainAxisAlignment: compact
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Tooltip(
                message: 'Tu biblioteca',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: goLibrary,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.library_music_rounded,
                          color: pal.textMuted,
                          size: 26,
                        ),
                        if (!compact) ...[
                          const SizedBox(width: 14),
                          Text(
                            'Tu biblioteca',
                            style: TextStyle(
                              color: pal.textMuted,
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (!compact) ...[
                const Spacer(),
                IconButton(
                  tooltip: 'Actualizar',
                  iconSize: 20,
                  color: pal.textMuted,
                  onPressed: lib.load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ],
          ),
        ),
        if (!compact) ...[
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              children: [
                for (final f in const [
                  (LibraryFilter.playlists, 'Playlists'),
                  (LibraryFilter.albumes, 'Álbumes'),
                  (LibraryFilter.artistas, 'Artistas'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.$2, style: const TextStyle(fontSize: 13)),
                      selected: lib.filter == f.$1,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => lib.setFilter(f.$1),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: _searching ? 200 : 36,
                  height: 34,
                  child: _searching
                      ? TextField(
                          controller: _ctrl,
                          autofocus: true,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Buscar en tu biblioteca',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            contentPadding: EdgeInsets.zero,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(6),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: lib.setQuery,
                          onTapOutside: (_) {
                            if (_ctrl.text.isEmpty) {
                              setState(() => _searching = false);
                            }
                          },
                        )
                      : IconButton(
                          tooltip: 'Buscar en tu biblioteca',
                          iconSize: 18,
                          color: pal.textMuted,
                          onPressed: () => setState(() => _searching = true),
                          icon: const Icon(Icons.search_rounded),
                        ),
                ),
              ],
            ),
          ),
        ],
        Expanded(
          child: lib.loading && lib.playlists.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : lib.error != null
              ? Center(
                  child: TextButton(
                    onPressed: lib.load,
                    child: const Text('Reintentar'),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 6 : 8,
                    0,
                    compact ? 6 : 8,
                    8,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) =>
                      _LibraryRow(item: items[i], compact: compact),
                ),
        ),
      ],
    );
  }
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({required this.item, required this.compact});
  final CardItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final subtitle = demoMode
        ? const {'artist': 'Artista', 'album': 'Álbum'}[item.type] ??
              (item.subtitle.startsWith('Podcast') ? 'Podcast' : 'Playlist')
        : switch (item.type) {
            'artist' => 'Artista',
            'album' => 'Álbum • ${item.subtitle}',
            _ when item.id == 'LM' => 'Playlist • Tus favoritas',
            _ when item.subtitle.startsWith('Podcast') => item.subtitle,
            _ => 'Playlist • ${item.subtitle}',
          };
    final row = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => openCard(context, item),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          mainAxisAlignment: compact
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            coverFor(item, compact ? 50 : 48),
            if (!compact) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return compact
        ? Tooltip(
            message: item.title,
            waitDuration: const Duration(milliseconds: 300),
            child: row,
          )
        : row;
  }
}
