import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:convert';
import '../widgets/app_navigation_technicien.dart';
import '../widgets/header.dart';
import '../../screens/chat_bot.dart'; // Assure you have the correct path to ChatScreen

/// Modèle représentant un ticket résolu (liste).
class ResolvedTicket {
  final String ticketNumber;
  final String title;
  final String description;
  final String solution;
  final String technician;

  ResolvedTicket({
    required this.ticketNumber,
    required this.title,
    required this.description,
    required this.solution,
    required this.technician,
  });

  factory ResolvedTicket.fromJson(Map<String, dynamic> json) {
    return ResolvedTicket(
      ticketNumber: json['ticketNumber'] as String,
      title:        json['title'] as String,
      description:  json['description'] as String,
      solution:     json['solution'] as String,
      technician:   json['technician'] as String,
    );
  }
}

/// Service HTTP pour récupérer tous les tickets résolus.
class TicketService {
  // Si tu es sur émulateur Android : 10.0.2.2 pointe vers localhost de la machine hôte.
  // Sur iOS Simulator, mets "http://localhost:3000/api/tickets".
  // Sur un appareil réel, remplace par l’IP LAN de ta machine (ex. http://192.168.x.x:3000/api/tickets).
  static const String _baseUrl = 'http://10.0.2.2:3000/api/ticket';

  /// Appelle GET /resolvedTickets
  static Future<List<ResolvedTicket>> fetchAllResolvedTickets() async {
    final uri = Uri.parse('$_baseUrl/resolvedTickets');
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final Map<String, dynamic> body = json.decode(response.body);
      if (body['err'] == true) {
        return <ResolvedTicket>[];
      }
      final List<dynamic> data = body['rows'] as List<dynamic>;
      return data.map((item) => ResolvedTicket.fromJson(item)).toList();
    } else {
      throw Exception('Échec de la requête (${response.statusCode})');
    }
  }
}

/// Écran “Knowledge Base” qui affiche la liste de tous les tickets résolus
/// et propose un champ de recherche par titre côté à côte d’un compteur,
/// puis un bouton “Chatbot” en bas, avec un design modernisé.
class KnowledgeBaseTechScreen extends StatefulWidget {
  static const routeName = '/knowledge-base';

  const KnowledgeBaseTechScreen({Key? key}) : super(key: key);

  @override
  _KnowledgeBaseTechScreenState createState() => _KnowledgeBaseTechScreenState();
}

class _KnowledgeBaseTechScreenState extends State<KnowledgeBaseTechScreen> {
  bool _isLoading     = true;
  String? _errorMessage;
  List<ResolvedTicket> _tickets = [];

  // Contrôleur et requête pour la barre de recherche
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadResolvedTickets();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Charge tous les tickets résolus depuis l’API
  Future<void> _loadResolvedTickets() async {
    setState(() {
      _isLoading     = true;
      _errorMessage  = null;
      _tickets       = [];
    });

    try {
      final List<ResolvedTicket> fetched =
          await TicketService.fetchAllResolvedTickets();
      setState(() {
        _tickets = fetched;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur lors du chargement : ${e.toString()}';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Filtre localement la liste des tickets selon _searchQuery
  List<ResolvedTicket> get _filteredTickets {
    if (_searchQuery.isEmpty) return _tickets;
    return _tickets.where((ticket) {
      return ticket.title.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  /// Widget pour afficher un ticket dans une carte au style moderne.
  Widget _buildTicketCard(ResolvedTicket ticket) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.10),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200, width: 1.3),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          // Optionally show details in a dialog or bottom sheet
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Modern header with white gradient, icon, and glass effect
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.white, Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.13),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.08),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.10),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(8),
                    child: const Icon(Icons.verified, color: Colors.black, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ticket #${ticket.ticketNumber}',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green, size: 17),
                        const SizedBox(width: 5),
                        Text(
                          'Resolved',
                          style: TextStyle(
                            color: Colors.green.withOpacity(0.97),
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Card body with modern spacing, divider, and subtle glass effect
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _itemRow(Icons.title_rounded, 'Title', ticket.title),
                  const SizedBox(height: 12),
                  _itemRow(Icons.description_outlined, 'Description', ticket.description),
                  const SizedBox(height: 12),
                  _itemRow(Icons.lightbulb_outline, 'Solution', ticket.solution),
                  const SizedBox(height: 12),
                  _itemRow(Icons.person_outline, 'Technician', ticket.technician),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Modern row with icon, label, and value.
  Widget _itemRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.black, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                    fontSize: 14.5,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: TextStyle(
                    color: Colors.grey.shade800,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // On récupère la liste filtrée à afficher
    final displayedTickets = _filteredTickets;

    return Scaffold(
      appBar: Header(
        title: 'Knowledge Base',
        subtitle: 'OPM Management System',
      ),
      drawer: AppNavigationDrawer(currentRoute: KnowledgeBaseTechScreen.routeName),
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Column(
            children: [
            // 1) Modern search bar + counter with glassmorphism effect
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Row(
              children: [
                // Glassmorphic search bar
                Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                    color: Colors.indigo.withOpacity(0.07),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: Colors.indigo.shade100.withOpacity(0.5),
                    width: 1.1,
                  ),
                  ),
                  child: TextField(
                  controller: _searchController,
                  style: TextStyle(
                    fontSize: 15.5,
                    color: const Color.fromARGB(255, 0, 0, 0),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search by title...',
                    hintStyle: TextStyle(
                    color: const Color.fromARGB(255, 177, 177, 177),
                    fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: Icon(Icons.search, size: 20, color: Colors.indigo.shade400),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  ),
                ),
                ),
                const SizedBox(width: 14),
                // Modern counter with gradient and subtle shadow
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                    color: Colors.indigo.withOpacity(0.10),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                    ),
                  ],
                  ),
                  child: Row(
                  children: [
                    Icon(Icons.filter_alt_rounded, color: Colors.black.withOpacity(0.92), size: 18),
                    const SizedBox(width: 6),
                    Text(
                    '${displayedTickets.length}',
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 15.5,
                      letterSpacing: 0.2,
                    ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                    'found',
                    style: TextStyle(
                      color: Colors.black.withOpacity(0.93),
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                    ),
                  ],
                  ),
                ),],
              ),
            ),

            // 2) Contenu principal (chargement, erreurs, liste filtrée)
            if (_isLoading)
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_errorMessage != null) ...[
              Expanded(
                child: Center(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            ] else if (displayedTickets.isEmpty) ...[
              Expanded(
                child: Center(
                  child: Text(
                    'No tickets found.',
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
                  ),
                ),
              )
            ] else ...[
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadResolvedTickets,
                  color: Colors.blue.shade600,
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: displayedTickets.length,
                    itemBuilder: (ctx, i) {
                      return _buildTicketCard(displayedTickets[i]);
                    },
                  ),
                ),
              ),
            ],

            // 3) Bouton Chatbot en bas
            // Modern Chatbot button with glassmorphism and shadow
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                BoxShadow(
                  color: Colors.indigo.withOpacity(0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
                ],
                border: Border.all(
                color: Colors.indigo.shade100.withOpacity(0.4),
                width: 1.1,
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ChatScreen(
                    ticketId: 'ticket_123',   // À remplacer si besoin
                    userId: 'user_456',       // À remplacer si besoin
                    authToken: 'auth_token_789', // À remplacer si besoin
                    ),
                  ),
                  );
                },
                icon: Container(
                  decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.indigo, Colors.indigoAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 22),
                ),
                label: const Text(
                  'Chatbot',
                  style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  letterSpacing: 0.2,
                  color: Colors.indigo, // Set text color to Indigo
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: const Color.fromARGB(255, 0, 0, 0),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                ),
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
