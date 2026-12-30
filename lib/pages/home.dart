import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:relit/components/app_bar.dart';
import 'package:relit/components/drawer.dart';
import 'package:relit/components/nav_bar.dart';

class Visit {
  const Visit({
    required this.title,
    required this.location,
    required this.date,
    required this.category,
    required this.icon,
    required this.attachments,
  });

  final String title;
  final String location;
  final String date;
  final String category;
  final IconData icon;
  final int attachments;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.title});

  final String title;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _selectedFilter = 'Tutte';

  // TODO: Demonstration data. Replace with the encrypted repository.
  static const List<Visit> _visits = [
    Visit(
      title: 'Analisi del sangue completo',
      location: 'Centro Medico Sant\'Agostino',
      date: '12 Dic 2026',
      category: 'Analisi',
      icon: Icons.biotech_outlined,
      attachments: 1,
    ),
    Visit(
      title: 'Visita Oculistica',
      location: 'Studio Dott. Marco Bellini',
      date: '03 Nov 2026',
      category: 'Oculistica',
      icon: Icons.visibility_outlined,
      attachments: 2,
    ),
    Visit(
      title: 'Controllo Dermatologico',
      location: 'Istituto Clinico Città Studi',
      date: '18 Ott 2026',
      category: 'Dermatologia',
      icon: Icons.medical_information_outlined,
      attachments: 1,
    ),
    Visit(
      title: 'Elettrocardiogramma a riposo',
      location: 'Ospedale San Raffaele',
      date: '29 Set 2026',
      category: 'Cardiologia',
      icon: Icons.monitor_heart_outlined,
      attachments: 1,
    ),
  ];

  static const List<String> _filters = [
    'Tutte',
    'Cardiologia',
    'Analisi',
    'Oculistica',
    'Dermatologia',
  ];

  List<Visit> get _filteredVisits {
    if (_selectedFilter == 'Tutte') {
      return _visits;
    }

    return _visits.where((visit) => visit.category == _selectedFilter).toList();
  }

  void _showPlaceholder(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature: funzionalità non ancora disponibile.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Builds the greeting section.
  Widget _buildGreeting(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bentornato!',
          style: textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.w400,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'La tua salute, sempre in ordine.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // Builds the upcoming appointment card.
  Widget _buildNextAppointment(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Prossimo appuntamento',
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              'Esempio',
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          color: colorScheme.primaryContainer,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showPlaceholder('Dettagli appuntamento'),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: colorScheme.onPrimaryContainer.withAlpha(20),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.monitor_heart_outlined,
                          color: colorScheme.onPrimaryContainer,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Visita Cardiologica',
                              style: textTheme.titleMedium?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Dott.ssa Elena Conti · Humanitas',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Divider(color: colorScheme.onPrimaryContainer.withAlpha(35)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 17,
                        color: colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '14 Gen 2027 · 10:30',
                          style: textTheme.labelMedium?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Builds the specialty filters.
  Widget _buildFilters(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = _selectedFilter == filter;

          return FilterChip(
            label: Text(filter),
            selected: isSelected,
            showCheckmark: isSelected,
            onSelected: (_) {
              setState(() {
                _selectedFilter = filter;
              });
            },
            backgroundColor: colorScheme.surfaceContainerLow,
            selectedColor: colorScheme.secondaryContainer,
            side: BorderSide(
              color: isSelected
                  ? Colors.transparent
                  : colorScheme.outlineVariant,
            ),
            labelStyle: TextStyle(
              color: isSelected
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          );
        },
      ),
    );
  }

  // Builds an individual visit card.
  Widget _buildVisitCard(BuildContext context, Visit visit) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showPlaceholder('Dettagli: ${visit.title}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  visit.icon,
                  color: colorScheme.onSecondaryContainer,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      visit.location,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 10,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          visit.date,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (visit.attachments > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.attach_file,
                                  size: 13,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${visit.attachments} allegati',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  // Builds the visits section.
  Widget _buildVisitsSection(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visits = _filteredVisits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Le tue visite',
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w400,
              ),
            ),
            Text(
              '${visits.length} archiviate',
              style: textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (visits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'Nessuna visita in questa categoria.',
                style: textTheme.bodyMedium,
              ),
            ),
          )
        else
          ...visits.map(
            (visit) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildVisitCard(context, visit),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: RelitAppBar(title: widget.title, showProfileIcon: true,),
      drawer: AppDrawer(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildGreeting(context),

                const SizedBox(height: 30),

                _buildNextAppointment(context),

                const SizedBox(height: 28),

                _buildFilters(context),

                const SizedBox(height: 24),

                _buildVisitsSection(context),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPlaceholder('Nuova visita'),
        icon: const Icon(Icons.add),
        label: const Text('Nuova visita'),
      ),
      bottomNavigationBar: RelitNavBar(
        currentPath: GoRouterState.of(context).uri.path,
      ),
    );
  }
}
