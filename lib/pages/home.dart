import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:relit/components/app_bar.dart';
import 'package:relit/components/drawer.dart';

import "../services/auth_service.dart";

// Represents a category of medical visits.
class VisitType {
  const VisitType({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String description;
  final IconData icon;
  final bool isCustom;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.title});

  final String title;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AuthService _authService = AuthService();

  bool isAddVisitMenuOpen = false;

  // Default visit categories.
  static const List<VisitType> _defaultVisitTypes = [
    VisitType(
      id: "general",
      name: "Medicina generale",
      description: "Visite dal medico di base e controlli generali.",
      icon: Icons.local_hospital_outlined,
    ),
    VisitType(
      id: "specialist",
      name: "Visite specialistiche",
      description: "Visite presso medici specialisti.",
      icon: Icons.medical_services_outlined,
    ),
    VisitType(
      id: "laboratory",
      name: "Esami e analisi",
      description: "Esami del sangue e analisi di laboratorio.",
      icon: Icons.science_outlined,
    ),
    VisitType(
      id: "imaging",
      name: "Diagnostica per immagini",
      description: "Radiografie, ecografie e altri esami diagnostici.",
      icon: Icons.image_search_outlined,
    ),
    VisitType(
      id: "follow_up",
      name: "Controlli e follow-up",
      description: "Visite di controllo e appuntamenti successivi.",
      icon: Icons.event_repeat_outlined,
    ),
    VisitType(
      id: "other",
      name: "Altre prestazioni",
      description: "Altre prestazioni sanitarie.",
      icon: Icons.more_horiz,
    ),
  ];

  // User-created visit categories.
  // TODO: Persist these categories through the encrypted data repository.
  final List<VisitType> _customVisitTypes = [];

  // Returns all available visit categories.
  List<VisitType> get _allVisitTypes => [
    ..._defaultVisitTypes,
    ..._customVisitTypes,
  ];

  // Handles user logout.
  Future<void> _logout() async {
    await _authService.logout();

    if (!mounted) return;

    context.go("/landing");
  }

  // Displays a temporary placeholder message.
  void _showPlaceholder(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("$feature: funzionalità non ancora disponibile.")),
    );
  }

  // Toggles the visit creation menu.
  void _toggleAddVisitMenu() {
    setState(() {
      isAddVisitMenuOpen = !isAddVisitMenuOpen;
    });
  }

  // Selects a visit category.
  void _selectVisitType(VisitType type) {
    setState(() {
      isAddVisitMenuOpen = false;
    });

    _openNewVisitPage(type);
  }

  // Opens the new visit creation page.
  void _openNewVisitPage(VisitType type) {
    // TODO: Navigate to the new visit page.
    // Pass the selected VisitType to the destination page.

    _showPlaceholder("Nuova visita: ${type.name}");
  }

  // Creates a custom visit category.
  Future<void> _addCustomVisitType() async {
    setState(() {
      isAddVisitMenuOpen = false;
    });

    final controller = TextEditingController();

    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.add_circle_outline),
          title: const Text("Nuova tipologia"),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: "Nome della tipologia",
              hintText: "Es. Cardiologia",
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Annulla"),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, controller.text);
              },
              child: const Text("Crea"),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (!mounted || name == null) return;

    final normalizedName = name.trim();

    if (normalizedName.isEmpty) return;

    // Prevent duplicate category names.
    final alreadyExists = _allVisitTypes.any(
      (type) => type.name.toLowerCase() == normalizedName.toLowerCase(),
    );

    if (alreadyExists) {
      _showPlaceholder("Questa tipologia esiste già");
      return;
    }

    final newType = VisitType(
      id: "custom_${DateTime.now().microsecondsSinceEpoch}",
      name: normalizedName,
      description: "Tipologia personalizzata.",
      icon: Icons.bookmark_outline,
      isCustom: true,
    );

    setState(() {
      _customVisitTypes.add(newType);
    });

    // TODO: Save the custom category through the encrypted data repository.

    _openNewVisitPage(newType);
  }

  // Opens the document source selection sheet.
  void _showAddDocumentOptions() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: const Text("Carica un file"),
                  subtitle: const Text("PDF e altri documenti"),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showPlaceholder("Carica un file");
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text("Scegli una foto"),
                  subtitle: const Text("Dalla galleria"),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showPlaceholder("Scegli una foto");
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const Text("Scatta una foto"),
                  subtitle: const Text("Usa la fotocamera"),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showPlaceholder("Scatta una foto");
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Builds the main page heading.
  Widget _buildPageHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "IL TUO SPAZIO PERSONALE",
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                "La tua salute,\norganizzata.",
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  height: 1.15,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                "Visite, documenti e informazioni sanitarie "
                "sempre a portata di mano.",
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 16),

        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Icon(
            Icons.health_and_safety_outlined,
            size: 34,
            color: colorScheme.onSecondaryContainer,
          ),
        ),
      ],
    );
  }

  // Builds the main visits section.
  Widget _buildVisitsSection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colorScheme.primary.withAlpha(70)),
      ),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: colorScheme.primary, width: 4),
          ),
        ),
        child: ExpansionTile(
          key: const PageStorageKey<String>("visits"),
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          leading: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.medical_services,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          title: Text(
            "La tua storia clinica",
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          subtitle: Text("${_allVisitTypes.length} tipologie disponibili"),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Esplora i tuoi archivi per tipologia.",
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),

            const SizedBox(height: 16),

            _buildVisitCategories(context),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _addCustomVisitType,
                icon: const Icon(Icons.add),
                label: const Text("Crea tipologia personalizzata"),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Builds the visit category chips.
  Widget _buildVisitCategories(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final backgrounds = [
      colorScheme.primaryContainer,
      colorScheme.secondaryContainer,
      colorScheme.tertiaryContainer,
      colorScheme.surfaceContainerHigh,
    ];

    final foregrounds = [
      colorScheme.onPrimaryContainer,
      colorScheme.onSecondaryContainer,
      colorScheme.onTertiaryContainer,
      colorScheme.onSurface,
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: [
        for (var index = 0; index < _allVisitTypes.length; index++)
          ActionChip(
            avatar: CircleAvatar(
              radius: 13,
              backgroundColor: backgrounds[index % backgrounds.length],
              child: Icon(
                _allVisitTypes[index].icon,
                size: 15,
                color: foregrounds[index % foregrounds.length],
              ),
            ),
            label: Text(_allVisitTypes[index].name),
            onPressed: () {
              // TODO: Open the selected visit category archive.
              _showPlaceholder("Visite: ${_allVisitTypes[index].name}");
            },
          ),
      ],
    );
  }

  // Builds a secondary expandable section.
  Widget _buildSectionTile({
    required String storageKey,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ExpansionTile(
      key: PageStorageKey<String>(storageKey),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: colorScheme.secondary),
      ),
      title: Text(
        title,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle),
      children: [child],
    );
  }

  // Builds the upcoming appointments content.
  Widget _buildAppointmentsContent(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 30,
            color: colorScheme.primary,
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Nessun appuntamento",
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  "I tuoi prossimi impegni appariranno qui.",
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Builds the documents content.
  Widget _buildDocumentsContent(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Icon(Icons.folder_open_outlined, size: 40, color: colorScheme.primary),

        const SizedBox(height: 10),

        Text("Il tuo archivio è vuoto", style: textTheme.titleMedium),

        const SizedBox(height: 6),

        Text(
          "Referti, prescrizioni e documenti sanitari "
          "saranno raccolti qui.",
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),

        const SizedBox(height: 16),

        FilledButton.tonalIcon(
          onPressed: _showAddDocumentOptions,
          icon: const Icon(Icons.add),
          label: const Text("Aggiungi documento"),
        ),
      ],
    );
  }

  // Builds an individual medical profile item.
  Widget _buildProfileItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showPlaceholder(title),
    );
  }

  // Builds the medical profile content.
  Widget _buildMedicalProfile() {
    return Column(
      children: [
        _buildProfileItem(
          icon: Icons.medication_outlined,
          title: "Farmaci",
          subtitle: "Nessun farmaco registrato",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.warning_amber_outlined,
          title: "Allergie",
          subtitle: "Nessuna allergia registrata",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.medical_information_outlined,
          title: "Patologie",
          subtitle: "Nessuna patologia registrata",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.bloodtype_outlined,
          title: "Gruppo sanguigno",
          subtitle: "Non specificato",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.contact_emergency_outlined,
          title: "Contatto di emergenza",
          subtitle: "Non specificato",
        ),
      ],
    );
  }

  // Builds additional medical information.
  Widget _buildAdditionalInformation() {
    return Column(
      children: [
        _buildProfileItem(
          icon: Icons.health_and_safety_outlined,
          title: "Assicurazione sanitaria",
          subtitle: "Non specificata",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.local_hospital_outlined,
          title: "Medico di riferimento",
          subtitle: "Non specificato",
        ),
        const Divider(height: 1),
        _buildProfileItem(
          icon: Icons.notes_outlined,
          title: "Note personali",
          subtitle: "Nessuna nota registrata",
        ),
      ],
    );
  }

  // Builds a visit category menu item.
  Widget _buildVisitMenuItem(VisitType type) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Icon(type.icon, color: colorScheme.primary),
      title: Text(type.name),
      subtitle: Text(
        type.isCustom ? "Tipologia personalizzata" : type.description,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _selectVisitType(type),
    );
  }

  // Builds the floating visit selection menu.
  Widget _buildVisitMenu(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colorScheme.surfaceContainer,
      elevation: 8,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.add_chart,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Nuova visita",
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          "Scegli una tipologia",
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            for (final type in _allVisitTypes) _buildVisitMenuItem(type),

            const Divider(height: 1),

            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: Icon(
                Icons.add_circle_outline,
                color: colorScheme.primary,
              ),
              title: const Text("Crea una tipologia personalizzata"),
              onTap: _addCustomVisitType,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mediaQuery = MediaQuery.of(context);

    return Stack(
      children: [
        Scaffold(
          appBar: RelitAppBar(title: "Relit"),
          drawer: AppDrawer(),

          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 110),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Page introduction.
                    _buildPageHeader(context),

                    const SizedBox(height: 32),

                    // Main visits section.
                    _buildVisitsSection(context),

                    const SizedBox(height: 24),

                    // Secondary sections.
                    Card(
                      margin: EdgeInsets.zero,
                      color: colorScheme.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          _buildSectionTile(
                            storageKey: "appointments",
                            icon: Icons.calendar_month_outlined,
                            title: "Prossimi appuntamenti",
                            subtitle: "I tuoi impegni e controlli",
                            child: _buildAppointmentsContent(context),
                          ),

                          Divider(
                            height: 1,
                            indent: 72,
                            color: colorScheme.outlineVariant,
                          ),

                          _buildSectionTile(
                            storageKey: "documents",
                            icon: Icons.folder_open_outlined,
                            title: "I tuoi documenti",
                            subtitle: "Referti e documentazione",
                            child: _buildDocumentsContent(context),
                          ),

                          Divider(
                            height: 1,
                            indent: 72,
                            color: colorScheme.outlineVariant,
                          ),

                          _buildSectionTile(
                            storageKey: "medical_profile",
                            icon: Icons.person_outline,
                            title: "Profilo sanitario",
                            subtitle: "Le tue informazioni sanitarie",
                            child: _buildMedicalProfile(),
                          ),

                          Divider(
                            height: 1,
                            indent: 72,
                            color: colorScheme.outlineVariant,
                          ),

                          _buildSectionTile(
                            storageKey: "additional_information",
                            icon: Icons.info_outline,
                            title: "Altre informazioni",
                            subtitle: "Ulteriori dettagli del tuo profilo",
                            child: _buildAdditionalInformation(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Logout.
                    Center(
                      child: TextButton.icon(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout),
                        label: const Text("Esci dall'account"),
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Persistent background overlay.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !isAddVisitMenuOpen,
            child: AnimatedOpacity(
              opacity: isAddVisitMenuOpen ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleAddVisitMenu,
                child: ColoredBox(color: colorScheme.scrim.withAlpha(55)),
              ),
            ),
          ),
        ),

        // Main floating action button.
        Positioned(
          right: 16,
          bottom: mediaQuery.padding.bottom + 16,
          child: FloatingActionButton(
            tooltip: "Aggiungi visita",
            onPressed: _toggleAddVisitMenu,
            child: AnimatedRotation(
              turns: isAddVisitMenuOpen ? 0.125 : 0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: const Icon(Icons.add),
            ),
          ),
        ),

        // Floating visit selection menu.
        Positioned(
          left: 16,
          right: 16,
          bottom: mediaQuery.padding.bottom + 88,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final menuWidth = constraints.maxWidth < 420
                  ? constraints.maxWidth
                  : 420.0;

              return Align(
                alignment: Alignment.bottomRight,
                child: SizedBox(
                  width: menuWidth,
                  child: IgnorePointer(
                    ignoring: !isAddVisitMenuOpen,
                    child: AnimatedSlide(
                      offset: isAddVisitMenuOpen
                          ? Offset.zero
                          : const Offset(0, 0.08),
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: isAddVisitMenuOpen ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: ExcludeSemantics(
                          excluding: !isAddVisitMenuOpen,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: mediaQuery.size.height * 0.65,
                            ),
                            child: _buildVisitMenu(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
