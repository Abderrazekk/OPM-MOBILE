import 'dart:convert';

import 'package:ff/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:multi_select_flutter/multi_select_flutter.dart';
import '../widgets/Headeradmin.dart';
import 'ticket_list.dart';
import '../../services/contract_service.dart';

class Technicien {
  final String id;
  final String firstName;
  final String lastName;

  Technicien({
    required this.id,
    required this.firstName,
    required this.lastName,
  });

  factory Technicien.fromJson(Map<String, dynamic> json) {
    return Technicien(
      id: json['_id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
    );
  }
}

class Commercial {
  final String id;
  final String firstName;
  final String lastName;

  Commercial({
    required this.id,
    required this.firstName,
    required this.lastName,
  });

  factory Commercial.fromJson(Map<String, dynamic> json) {
    return Commercial(
      id: json['_id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
    );
  }
}

class ContractDetailsScreen extends StatefulWidget {
  static const routeName = '/contract-details';
  final String contractId;
  final String contractName; // Add this
  final String siteName;
  final String contractType; // Add this
  final String contractNature;
  final DateTime startDate;
  final DateTime endDate;
  final String dueDate;
  final String sla;

  ContractDetailsScreen({
    super.key,
    required this.contractId,
    required this.contractName, // Add this
    required this.siteName,
    required this.contractType,
    required this.contractNature,
    required this.startDate,
    required this.endDate,
    required this.dueDate,
    required this.sla,
  });

  @override
  State<ContractDetailsScreen> createState() => _ContractDetailsScreenState();
}

class NewClientForm extends StatefulWidget {
  final String contractId;
  final String folderId;

  const NewClientForm({
    super.key,
    required this.contractId,
    required this.folderId,
  });

  @override
  State<NewClientForm> createState() => _NewClientFormState();
}

class _NewClientFormState extends State<NewClientForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String _selectedRole = 'clientUser';

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/addClient'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'folderID': widget.folderId,
          'contractId': widget.contractId,
          'data': {
            'firstName': _firstNameController.text,
            'lastName': _lastNameController.text,
            'email': _emailController.text,
            'phoneNumber': _phoneController.text,
            'typeAccount': _selectedRole,
          },
        }),
      );

      final responseBody = jsonDecode(response.body);
      if (response.statusCode == 200 && responseBody['err'] == false) {
        // ignore: use_build_context_synchronously
        Navigator.pop(context);
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Client ajouté avec succès'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw responseBody['message'] ?? 'Erreur inconnue';
      }
    } catch (e) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            TextFormField(
              controller: _firstNameController,
              decoration: const InputDecoration(labelText: 'First Name'),
              validator: (value) => value!.isEmpty ? 'Champ requis' : null,
            ),
            TextFormField(
              controller: _lastNameController,
              decoration: const InputDecoration(labelText: 'Last Name'),
              validator: (value) => value!.isEmpty ? 'Champ requis' : null,
            ),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              validator:
                  (value) =>
                      value!.isEmpty || !value.contains('@')
                          ? 'Email invalide'
                          : null,
            ),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Phone Number'),
              keyboardType: TextInputType.phone,
            ),
            DropdownButtonFormField<String>(
              value: _selectedRole,
              items:
                  ['clientUser', 'clientManager']
                      .map(
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(
                            role == 'clientUser'
                                ? 'Client' // Changed from French
                                : 'Manager',
                          ),
                        ),
                      )
                      .toList(),
              onChanged: (value) => setState(() => _selectedRole = value!),
              decoration: const InputDecoration(labelText: 'Role'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submitForm,
              child: const Text('Add Client'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContractDetailsScreenState extends State<ContractDetailsScreen> {
  String _companyName = '';
  final DateFormat dateFormat = DateFormat('MM/dd/yyyy');
  List<Technicien> _allTechniciens = [];
  List<Commercial> _allCommercials = [];
  List<Map<String, dynamic>> _teamMembers = [];
  Map<String, dynamic> _contractDetails = {};
  bool _isLoading = true;
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _allClients = [];
  List<Map<String, dynamic>> _pmvs = [];
  int _currentPage = 1;
  final int _pageSize = 5;
  int _customerCurrentPage = 1;
  final int _customerPageSize = 5;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadContractDetails();
    _fetchTechniciens();
    _fetchCommercials();
  }

  Future<void> _loadContractDetails() async {
    try {
      final details = await _fetchContractDetails();
      if (details['rows'] == null) throw 'Contract data is empty';

      final folderId = details['rows']['folderId']?.toString() ?? '';
      if (folderId.isNotEmpty) {
        final folderResponse = await http.get(
          Uri.parse('http://10.0.2.2:3000/api/folder/getFolderById/$folderId'),
        );
        if (folderResponse.statusCode == 200) {
          final folderData = jsonDecode(folderResponse.body);
          _companyName = folderData['rows']['name']?.toString() ?? '';
        }
      }

      if (mounted) {
        setState(() {
          _contractDetails = details;
          _teamMembers = _parseTeamMembers(details);
          _customers = _parseCustomers(details);
          _pmvs = _parsePMVs(details);
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading contract: $e');
      if (mounted) {
        _showErrorDialog('Loading error: ${e.toString()}');
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> _parsePMVs(Map<String, dynamic> contractData) {
    final pmvs = contractData['rows']?['Vistepreventive'] as List? ?? [];
    return pmvs.map<Map<String, dynamic>>((pmv) {
      return {
        'id': pmv['_id']?.toString() ?? '',
        'title': pmv['title'] ?? '',
        'startDate':
            pmv['startDate'] != null
                ? DateFormat(
                  'yyyy-MM-dd',
                ).format(DateTime.parse(pmv['startDate']))
                : '',
        'endDate':
            pmv['endDate'] != null
                ? DateFormat(
                  'yyyy-MM-dd',
                ).format(DateTime.parse(pmv['endDate']))
                : '',
        'status': pmv['status'] ?? 'Pending',
        'siteName': pmv['siteID']?['nomSite'] ?? '',
        'technicians':
            (pmv['technicians'] as List? ?? []).map((tech) {
              return {
                'id': tech['_id']?.toString() ?? '',
                'name': '${tech['firstName']} ${tech['lastName']}',
              };
            }).toList(),
      };
    }).toList();
  }

  Future<Map<String, dynamic>> _fetchContractDetails() async {
    try {
      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/contract/getContractById/${widget.contractId}',
        ),
      );
      final responseBody = jsonDecode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw 'HTTP Error: ${response.statusCode}';
    } catch (e) {
      throw 'Fetch error: $e';
    }
  }

  void _addTeamMember(dynamic member, String role) async {
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/addTechnician'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contractId': widget.contractId,
          'technician': member.id,
          'teamLeader': false,
        }),
      );

      final responseBody = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw responseBody['message'] ?? 'Erreur lors de l\'ajout';
      }

      // Rafraîchir les données
      final updatedContract = await _fetchContractDetails();
      if (mounted) {
        setState(() {
          _teamMembers = _parseTeamMembers(updatedContract);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: ${e.toString()}'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  // Ajouter le parsing des membres d'équipe
  List<Map<String, dynamic>> _parseTeamMembers(
    Map<String, dynamic> contractData,
  ) {
    final List<Map<String, dynamic>> members = [];

    // Récupérer les techniciens
    final technicians =
        (contractData['rows']?['technicians'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(
              (t) => {
                'id': t['technician']?['_id']?.toString() ?? '',
                'name':
                    '${t['technician']?['firstName']} ${t['technician']?['lastName']}',
                'role': 'Technician',
                'isTeamLeader': t['teamLeader'] ?? false,
              },
            )
            .toList();

    members.addAll(technicians);

    // Récupérer le commercial existant
    final commercial =
        contractData['rows']?['commercial'] as Map<String, dynamic>?;
    if (commercial != null) {
      members.add({
        'id': commercial['_id']?.toString() ?? '',
        'name': '${commercial['firstName']} ${commercial['lastName']}',
        'role': 'Commercial',
        'isTeamLeader': false,
      });
    }

    return members;
  }

  // Dans _ContractDetailsScreenState
  // Corriger la méthode de parsing des clients
  List<Map<String, dynamic>> _parseCustomers(
    Map<String, dynamic> contractData,
  ) {
    final clients = contractData['rows']?['clients'] as List? ?? [];
    return clients.map<Map<String, dynamic>>((client) {
      return {
        'id': client['_id']?.toString() ?? '',
        'name': '${client['firstName']} ${client['lastName']}',
        'email': client['email'] ?? 'Email non fourni',
        'phone': client['phoneNumber']?.toString() ?? 'Non renseigné',
        'role': client['role'] ?? 'clientUser',
        'status': (client['valid'] ?? false) ? 'Actif' : 'Inactif',
      };
    }).toList();
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Erreur'),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  //add team member button
  void _showAddTeamMemberDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 8,
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.group_add, size: 48, color: Colors.blue[700]),
                const SizedBox(height: 16),
                Text(
                  'Add Team Member',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueGrey[900],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.pop(context);
                          _showTechnicianSelectionDialog(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue[100]!),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.engineering,
                                color: Colors.blue[700],
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Technician',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blueGrey[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.pop(context);
                          _showCommercialSelectionDialog(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green[100]!),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.person,
                                color: Colors.green[700],
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Commercial',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blueGrey[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTechnicianSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            if (_allTechniciens.isEmpty) {
              _fetchTechniciens(setStateDialog);
            }

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 10,
              backgroundColor: Colors.white,
              child: Container(
                width: 400,
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.engineering,
                            color: Colors.blue[700],
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          'Select Technician',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child:
                          _allTechniciens.isEmpty
                              ? _buildLoadingWidget()
                              : ListView.separated(
                                itemCount: _allTechniciens.length,
                                separatorBuilder:
                                    (_, __) => Divider(
                                      height: 1,
                                      color: Colors.grey[200],
                                    ),
                                itemBuilder: (context, index) {
                                  final tech = _allTechniciens[index];
                                  final isAdded = _teamMembers.any(
                                    (m) => m['id'] == tech.id,
                                  );

                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.blue[100],
                                      child: Icon(
                                        Icons.person,
                                        color: Colors.blue[700],
                                      ),
                                    ),
                                    title: Text(
                                      '${tech.firstName} ${tech.lastName}',
                                      style: TextStyle(
                                        color:
                                            isAdded
                                                ? Colors.grey
                                                : Colors.blueGrey[900],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    trailing:
                                        isAdded
                                            ? Icon(
                                              Icons.check_circle,
                                              color: Colors.green[600],
                                            )
                                            : Icon(
                                              Icons.add_circle_outline,
                                              color: Colors.blue[700],
                                            ),
                                    enabled: !isAdded,
                                    onTap:
                                        isAdded
                                            ? null
                                            : () {
                                              _addTeamMember(
                                                tech,
                                                'Technician',
                                              );
                                              Navigator.pop(context);
                                            },
                                  );
                                },
                              ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.blue[800],
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLoadingWidget() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 20),
        Text(
          'Chargement des techniciens...',
          style: TextStyle(color: Colors.grey[600]),
        ),
      ],
    );
  }

  Future<void> _fetchTechniciens([
    void Function(void Function())? updateState,
  ]) async {
    try {
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/tech/getListTechnician'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List techniciensData = data['rows'] ?? [];

        // Utiliser updateState si disponible (pour la boîte de dialogue)
        if (updateState != null) {
          updateState(() {
            _allTechniciens =
                techniciensData
                    .map<Technicien>((t) => Technicien.fromJson(t))
                    .toList();
          });
        } else {
          setState(() {
            _allTechniciens =
                techniciensData
                    .map<Technicien>((t) => Technicien.fromJson(t))
                    .toList();
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur serveur: ${response.statusCode}')),
        );
      }
    } catch (e) {
      print('Erreur fetch techniciens: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur de connexion')));
    }
  }

  void _deleteTeamMember(String memberId) async {
    try {
      final response = await http.post(
        Uri.parse(
          'http://10.0.2.2:3000/api/contract/deleteMemberEquipefromContract',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'contractID': widget.contractId, 'id': memberId}),
      );

      if (response.statusCode == 200) {
        final updatedContract = await _fetchContractDetails();
        setState(() => _teamMembers = _parseTeamMembers(updatedContract));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur : ${e.toString()}')));
    }
  }

  //commercial
  Future<void> _fetchCommercials() async {
    try {
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/user/getListCommercial'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List commercialsData = data['rows'] ?? [];

        setState(() {
          _allCommercials =
              commercialsData
                  .map<Commercial>((c) => Commercial.fromJson(c))
                  .toList();
        });
      }
    } catch (e) {
      print('Erreur fetch commerciaux: $e');
    }
  }

  void _showCommercialSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 10,
              backgroundColor: Colors.white,
              child: Container(
                width: 400,
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.person,
                            color: Colors.green[700],
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          'Select Commercial',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      height: 300,
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child:
                          _allCommercials.isEmpty
                              ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircularProgressIndicator(),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Loading commercials...',
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ],
                              )
                              : ListView.separated(
                                itemCount: _allCommercials.length,
                                separatorBuilder:
                                    (_, __) => Divider(
                                      height: 1,
                                      color: Colors.grey[200],
                                    ),
                                itemBuilder: (context, index) {
                                  final commercial = _allCommercials[index];
                                  final exists = _teamMembers.any(
                                    (m) => m['id'] == commercial.id,
                                  );

                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.green[100],
                                      child: Icon(
                                        Icons.person,
                                        color: Colors.green[700],
                                      ),
                                    ),
                                    title: Text(
                                      '${commercial.firstName} ${commercial.lastName}',
                                      style: TextStyle(
                                        color:
                                            exists
                                                ? Colors.grey
                                                : Colors.blueGrey[900],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    trailing:
                                        exists
                                            ? Icon(
                                              Icons.check_circle,
                                              color: Colors.green[600],
                                            )
                                            : Icon(
                                              Icons.add_circle_outline,
                                              color: Colors.green[700],
                                            ),
                                    enabled: !exists,
                                    onTap:
                                        exists
                                            ? null
                                            : () {
                                              _addCommercialToContract(
                                                commercial,
                                              );
                                              Navigator.pop(context);
                                            },
                                  );
                                },
                              ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.green[800],
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _addCommercialToContract(Commercial commercial) async {
    // Vérification supplémentaire
    if (commercial.id.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Invalid commercial ID')));
      return;
    }

    try {
      final scaffold = ScaffoldMessenger.of(context);
      scaffold.showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(width: 10),
              Text('Processing...'),
            ],
          ),
        ),
      );

      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/addCommercial'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contractId': widget.contractId,
          'commercial': commercial.id, // Nom de champ corrigé
        }),
      );

      scaffold.hideCurrentSnackBar();
      final responseBody = jsonDecode(response.body);

      print('Backend response: $responseBody'); // Log pour débogage

      if (response.statusCode == 200 && responseBody['err'] == false) {
        _loadContractDetails();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Commercial added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw responseBody['message'] ?? 'Unknown error';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  //customer add button

  // Afficher la boîte de dialogue pour ajouter un client
  void _showAddCustomerDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 8,
          backgroundColor: Colors.white,
          child: DefaultTabController(
            length: 2,
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 24,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.group_add,
                          color: Colors.blue[700],
                          size: 32,
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          'Customer Management',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF1A237E),
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                  ),
                  const TabBar(
                    labelColor: Color(0xFF1A237E),
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: Color(0xFF1A237E),
                    tabs: [
                      Tab(text: 'Existing Client'),
                      Tab(text: 'New Client'),
                    ],
                  ),
                  SizedBox(
                    height: 340,
                    child: TabBarView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: _buildExistingClientsTab(),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: NewClientForm(
                            contractId: widget.contractId,
                            folderId:
                                _contractDetails['rows']['folderId']
                                    ?.toString() ??
                                '',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 24,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.blueGrey[800],
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildExistingClientsTab() {
    return FutureBuilder(
      future: _fetchAllClients(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildClientLoadingWidget();
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Erreur: ${snapshot.error}',
              style: const TextStyle(color: Colors.red),
            ),
          );
        }

        if (_allClients.isEmpty) {
          return _buildNoClientsWidget();
        }

        return ListView.separated(
          itemCount: _allClients.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final client = _allClients[index];
            return Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blue[100],
                  child: Icon(Icons.person, color: Colors.blue[700]),
                ),
                title: Text(
                  '${client['firstName']} ${client['lastName']}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(client['email'], style: const TextStyle(fontSize: 13)),
                    if ((client['phoneNumber'] ?? '').isNotEmpty)
                      Text(
                        client['phoneNumber'],
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.person_add_alt_1,
                    size: 22,
                    color: Colors.blue,
                  ),
                  onPressed: () => _addClientToContract(client['_id']),
                  tooltip: 'Add Client',
                ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 16,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildNoClientsWidget() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.people_alt_outlined, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 16),
        const Text(
          'Aucun client disponible pour cette entreprise',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildClientLoadingWidget() {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 20),
        Text('Chargement des clients...'),
      ],
    );
  }

  // 1. Ajouter une variable de contrôle pour le chargement
  bool _isFetchingClients = false;

  // 2. Modifier _fetchAllClients pour contrôler les appels
  Future<void> _fetchAllClients() async {
    if (_isFetchingClients || _allClients.isNotEmpty) return;

    try {
      _isFetchingClients = true;

      final response = await http.get(
        Uri.parse(
          'http://10.0.2.2:3000/api/client/getListClientOldNotAffected/$_companyName',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['err'] == false && data['rows'] != null) {
          _allClients =
              (data['rows'] as List).map<Map<String, dynamic>>((client) {
                return {
                  '_id': client['_id']?.toString() ?? '',
                  'firstName': client['firstName'] ?? 'Prénom inconnu',
                  'lastName': client['lastName'] ?? 'Nom inconnu',
                  'email': client['email'] ?? '',
                  'phoneNumber': client['phoneNumber']?.toString() ?? '',
                  'valid': client['valid'] ?? false,
                };
              }).toList();
        }
      }
    } catch (e) {
      print('Erreur fetch clients: $e');
    } finally {
      _isFetchingClients = false;
    }
  }

  void _addClientToContract(String clientId) async {
    try {
      await _loadContractDetails(); // Maintenant valide
      setState(() {
        _customers = _parseCustomers(_contractDetails);
      });
      if (_customers.any((c) => c['id'] == clientId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Client already exists in contract')),
        );
        return;
      }
      final scaffold = ScaffoldMessenger.of(context);
      scaffold.showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(width: 10),
              Text('Ajout en cours...'),
            ],
          ),
          duration: Duration(seconds: 3),
        ),
      );

      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/client/affectOledCustemer'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'data': {
            '_id': widget.contractId,
            'client': clientId,
            'role': 'clientUser', // Rôle par défaut
          },
        }),
      );

      // Vérifier le type de réponse
      if (response.headers['content-type']?.contains('application/json') ==
          false) {
        throw 'Réponse serveur invalide: ${response.body}';
      }
      scaffold.hideCurrentSnackBar();

      final responseBody = jsonDecode(response.body);

      if (response.statusCode == 200 && responseBody['err'] == false) {
        _loadContractDetails(); // Attendre le rechargement
        setState(() {
          _customers = _parseCustomers(_contractDetails);
          print('Clients après ajout: $_customers');
        }); // Forcer un refresh

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Client ajouté avec succès'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw responseBody['message'] ?? 'Erreur inconnue';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erreur : ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _deleteCustomer(String customerId) async {
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/deleteUserfromContract'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contractId': widget.contractId,
          'clientId': customerId,
        }),
      );

      if (response.statusCode == 200) {
        _loadContractDetails();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de suppression: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // pmv add button
  void _showAddPmvDialog(BuildContext context) {
    final _titleController = TextEditingController();
    DateTime? _startDate;
    DateTime? _endDate;
    String? _selectedSite;
    List<String> _selectedTechnicians = [];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('New Preventive Visit'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      title: Text(
                        _startDate == null
                            ? 'Select Start Date'
                            : 'Start: ${DateFormat('yyyy-MM-dd').format(_startDate!)}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) setState(() => _startDate = date);
                      },
                    ),
                    ListTile(
                      title: Text(
                        _endDate == null
                            ? 'Select End Date'
                            : 'End: ${DateFormat('yyyy-MM-dd').format(_endDate!)}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _startDate ?? DateTime.now(),
                          firstDate: _startDate ?? DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) setState(() => _endDate = date);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: _selectedSite,
                      items:
                          (_contractDetails['rows']['listSite'] as List? ?? [])
                              .map<DropdownMenuItem<String>>((site) {
                                return DropdownMenuItem(
                                  value: site['_id']?.toString(),
                                  child: Text(
                                    site['nomSite']?.toString() ?? '',
                                  ),
                                );
                              })
                              .toList(),
                      onChanged:
                          (value) => setState(() => _selectedSite = value!),
                      decoration: const InputDecoration(labelText: 'Site'),
                    ),
                    const SizedBox(height: 16),
                    MultiSelectDialogField(
                      items:
                          _teamMembers
                              .where((member) => member['role'] == 'Technician')
                              .map(
                                (member) => MultiSelectItem(
                                  member['id'],
                                  member['name'],
                                ),
                              )
                              .toList(),
                      title: const Text('Assign Technicians'),
                      buttonText: const Text('Select Technicians'),
                      onConfirm: (values) {
                        _selectedTechnicians = values.cast<String>();
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (_titleController.text.isNotEmpty &&
                        _startDate != null &&
                        _endDate != null &&
                        _selectedSite != null &&
                        _selectedTechnicians.isNotEmpty) {
                      final visitData = {
                        'data': {
                          'title': _titleController.text,
                          'startDate': _startDate!.toIso8601String(),
                          'endDate': _endDate!.toIso8601String(),
                          'siteID': _selectedSite,
                          'technicians': _selectedTechnicians,
                          'clientId':
                              _customers.isNotEmpty
                                  ? _customers.first['id']
                                  : '',
                        },
                        'contractID': widget.contractId,
                      };

                      try {
                        final response = await http.post(
                          Uri.parse(
                            'http://10.0.2.2:3000/api/contract/addOnePlanificationVistePreventive',
                          ),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode(visitData),
                        );

                        if (response.statusCode == 200) {
                          _loadContractDetails();
                          Navigator.pop(context);
                        }
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: ${e.toString()}')),
                        );
                      }
                    }
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange[100]!;
      case 'in progress':
        return Colors.blue[100]!;
      case 'done':
        return Colors.green[100]!;
      default:
        return Colors.grey[100]!;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: const Headeradmin(title: 'Contract Details'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildContractHeader(),
            const SizedBox(height: 32),
            _buildContractInformation(),
            const SizedBox(height: 32),
            _buildSlaSection(),
            const SizedBox(height: 32),
            _buildTeamManagementSection(),
            const SizedBox(height: 32),
            _buildCustomerManagementSection(),
            const SizedBox(height: 32),
            _buildPmvSection(),
          ],
        ),
      ),
    );
  }

  void _updateTeamLeaderStatus(String memberId, bool isLeader) async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 10),
              Text('Updating team leader...'),
            ],
          ),
        ),
      );

      await ApiService.updateTeamLeader(
        contractId: widget.contractId,
        technicianId: memberId,
        isTeamLeader: isLeader,
      );

      // Refresh data
      final updatedContract = await _fetchContractDetails();

      if (mounted) {
        setState(() {
          _contractDetails = updatedContract;
          _teamMembers = _parseTeamMembers(updatedContract);
        });
      }

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } catch (e) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );

      // Reload original state on error
      _loadContractDetails();
    }
  }

  Widget _buildContractHeader() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Centered header title
            Text(
              '${widget.contractType} - ${widget.contractNature}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                color: Colors.blueGrey[900],
                fontWeight: FontWeight.bold,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 30),
            // Bottom row with details and button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Contract details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.contractName} - ${widget.siteName}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.blueGrey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                // Tickets button
                ElevatedButton.icon(
                  icon: const Icon(Icons.confirmation_number, size: 20),
                  label: const Text('Tickets'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) =>
                                TicketListScreen(contractId: widget.contractId),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContractInformation() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.blue[800], size: 22),
                const SizedBox(width: 8),
                Text(
                  'Contract Timeline',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDateRow('Start Date', dateFormat.format(widget.startDate)),
            _buildDivider(),
            _buildDateRow('End Date', dateFormat.format(widget.endDate)),
            _buildDivider(),
            _buildDateRow('Due Date', widget.dueDate),
          ],
        ),
      ),
    );
  }

  Widget _buildDateRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.blueGrey[600],
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: Colors.blueGrey[900],
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(height: 1, color: Colors.grey[200], thickness: 1);
  }

  Widget _buildSlaSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.av_timer, color: Colors.blue[800], size: 22),
                const SizedBox(width: 8),
                Text(
                  'Service Level Agreement',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[100]!, width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.blue[800], size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.sla} Hours', // Display SLA value here
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamManagementSection() {
    final int totalPages = (_teamMembers.length / _pageSize).ceil();
    final int startIndex = (_currentPage - 1) * _pageSize;
    final int endIndex = startIndex + _pageSize;
    final currentPageItems = _teamMembers.sublist(
      startIndex.clamp(0, _teamMembers.length),
      endIndex.clamp(0, _teamMembers.length),
    );

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.people_alt, color: Colors.blue[800]),
                const SizedBox(width: 8),
                Text(
                  'Team Management',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onPressed: () => _showAddTeamMemberDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Team Leader')),
                  DataColumn(label: Text('Actions')),
                ],
                rows:
                    currentPageItems.map((member) {
                      final isCommercial = member['role'] == 'Commercial';
                      final isTechnician = member['role'] == 'Technician';

                      return DataRow(
                        cells: [
                          DataCell(Text(member['name'] ?? '')),
                          DataCell(Text(member['role'] ?? '')),
                          DataCell(
                            isTechnician
                                ? DropdownButton<bool>(
                                  value: member['isTeamLeader'] ?? false,
                                  items: const [
                                    DropdownMenuItem(
                                      value: false,
                                      child: Text('Member'),
                                    ),
                                    DropdownMenuItem(
                                      value: true,
                                      child: Text('Leader'),
                                    ),
                                  ],
                                  onChanged:
                                      (value) => _updateTeamLeaderStatus(
                                        member['id'],
                                        value!,
                                      ),
                                )
                                : Text(
                                  isCommercial ? 'Client Manager' : '',
                                  style: const TextStyle(color: Colors.grey),
                                ),
                          ),
                          DataCell(
                            isCommercial
                                ? const SizedBox()
                                : IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed:
                                      () => _deleteTeamMember(member['id']),
                                ),
                          ),
                        ],
                      );
                    }).toList(),
              ),
            ),
            if (_teamMembers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed:
                          _currentPage > 1
                              ? () => setState(() {
                                _currentPage--;
                              })
                              : null,
                    ),
                    Wrap(
                      spacing: 8,
                      children: List.generate(totalPages, (index) {
                        final pageNumber = index + 1;
                        return ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _currentPage == pageNumber
                                    ? Colors.blue[800]
                                    : Colors.white,
                            foregroundColor:
                                _currentPage == pageNumber
                                    ? Colors.white
                                    : Colors.blue[800],
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(12),
                          ),
                          onPressed:
                              () => setState(() => _currentPage = pageNumber),
                          child: Text('$pageNumber'),
                        );
                      }),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed:
                          _currentPage < totalPages
                              ? () => setState(() => _currentPage++)
                              : null,
                    ),
                  ],
                ),
              ),
            if (_teamMembers.isEmpty)
              Container(
                height: 100,
                alignment: Alignment.center,
                child: Text(
                  'No team members found',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerManagementSection() {
    final int totalPages = (_customers.length / _customerPageSize).ceil();
    final int startIndex = (_customerCurrentPage - 1) * _customerPageSize;
    final int endIndex = startIndex + _customerPageSize;
    final currentPageItems = _customers.sublist(
      startIndex.clamp(0, _customers.length),
      endIndex.clamp(0, _customers.length),
    );

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.group, color: Colors.blue[800], size: 24),
                const SizedBox(width: 12),
                Text(
                  'Customer Management',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.blueGrey[900],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Add'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => _showAddCustomerDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Email')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Actions')),
                ],
                rows:
                    currentPageItems.map((client) {
                      return DataRow(
                        cells: [
                          DataCell(Text(client['name'] ?? 'No name')),
                          DataCell(Text(client['email'] ?? 'No email')),
                          DataCell(
                            Text(client['phone']?.toString() ?? 'No phone'),
                          ),
                          DataCell(
                            Text(
                              client['role'] == 'clientUser'
                                  ? 'User'
                                  : 'Manager',
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    client['status'] == 'Active'
                                        ? Colors.green[100]
                                        : Colors.red[100],
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(client['status'] ?? 'Unknown'),
                            ),
                          ),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteCustomer(client['id']),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
              ),
            ),
            if (_customers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed:
                          _customerCurrentPage > 1
                              ? () => setState(() => _customerCurrentPage--)
                              : null,
                    ),
                    Wrap(
                      spacing: 8,
                      children: List.generate(totalPages, (index) {
                        final pageNumber = index + 1;
                        return ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _customerCurrentPage == pageNumber
                                    ? Colors.blue[800]
                                    : Colors.white,
                            foregroundColor:
                                _customerCurrentPage == pageNumber
                                    ? Colors.white
                                    : Colors.blue[800],
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(12),
                          ),
                          onPressed:
                              () => setState(
                                () => _customerCurrentPage = pageNumber,
                              ),
                          child: Text('$pageNumber'),
                        );
                      }),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed:
                          _customerCurrentPage < totalPages
                              ? () => setState(() => _customerCurrentPage++)
                              : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  //pmv section
  Widget _buildPmvSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.engineering, color: Colors.blue[800], size: 24),
                const SizedBox(width: 12),
                Text(
                  'Preventive Maintenance Visit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.blueGrey[900],
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => _showAddPmvDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Title')),
                  DataColumn(label: Text('Start Date')),
                  DataColumn(label: Text('End Date')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Site')),
                  DataColumn(label: Text('Assigned To')),
                  DataColumn(label: Text('Actions')), // New column
                ],
                rows:
                    _pmvs.map((visit) {
                      return DataRow(
                        cells: [
                          DataCell(Text(visit['title'])),
                          DataCell(Text(visit['startDate'])),
                          DataCell(Text(visit['endDate'])),
                          DataCell(
                            Chip(
                              label: Text(visit['status']),
                              backgroundColor: _getStatusColor(visit['status']),
                            ),
                          ),
                          DataCell(Text(visit['siteName'])),
                          DataCell(
                            Wrap(
                              spacing: 4,
                              children:
                                  (visit['technicians'] as List)
                                      .map<Widget>(
                                        (tech) =>
                                            Chip(label: Text(tech['name'])),
                                      )
                                      .toList(),
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.blue,
                                  ),
                                  onPressed:
                                      () => _showEditPmvDialog(context, visit),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => _deletePmv(visit['id']),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditPmvDialog(BuildContext context, Map<String, dynamic> visit) {
    final _titleController = TextEditingController(text: visit['title']);
    DateTime? _startDate = DateTime.tryParse(visit['startDate']);
    DateTime? _endDate = DateTime.tryParse(visit['endDate']);
    String? _selectedStatus = visit['status'];
    String? _selectedSite = visit['siteID'];
    List<String> _selectedTechnicians =
        (visit['technicians'] as List<dynamic>)
            .map<String>((tech) => tech['id'] as String)
            .toList();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Edit Preventive Visit'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: 16),
                    // Status Dropdown
                    DropdownButtonFormField<String>(
                      value: _selectedStatus,
                      items:
                          ['Pending', 'In progress', 'Done']
                              .map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(status),
                                ),
                              )
                              .toList(),
                      onChanged:
                          (value) => setState(() => _selectedStatus = value),
                      decoration: const InputDecoration(labelText: 'Status'),
                    ),
                    const SizedBox(height: 16),
                    // Date Pickers
                    ListTile(
                      title: Text(
                        _startDate == null
                            ? 'Select Start Date'
                            : 'Start: ${DateFormat('yyyy-MM-dd').format(_startDate!)}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _startDate ?? DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) setState(() => _startDate = date);
                      },
                    ),
                    ListTile(
                      title: Text(
                        _endDate == null
                            ? 'Select End Date'
                            : 'End: ${DateFormat('yyyy-MM-dd').format(_endDate!)}',
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate:
                              _endDate ?? (_startDate ?? DateTime.now()),
                          firstDate: _startDate ?? DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) setState(() => _endDate = date);
                      },
                    ),
                    // Site Selection
                    DropdownButtonFormField<String>(
                      value: _selectedSite,
                      items:
                          (_contractDetails['rows']['listSite'] as List? ?? [])
                              .map<DropdownMenuItem<String>>((site) {
                                return DropdownMenuItem(
                                  value: site['_id']?.toString(),
                                  child: Text(
                                    site['nomSite']?.toString() ?? '',
                                  ),
                                );
                              })
                              .toList(),
                      onChanged:
                          (value) => setState(() => _selectedSite = value),
                      decoration: const InputDecoration(labelText: 'Site'),
                    ),
                    const SizedBox(height: 16),
                    // Technicians Selection
                    MultiSelectDialogField<String>(
                      items:
                          _teamMembers
                              .where((member) => member['role'] == 'Technician')
                              .map<MultiSelectItem<String>>(
                                (member) => MultiSelectItem<String>(
                                  member['id'] as String,
                                  member['name'] as String,
                                ),
                              )
                              .toList(),
                      initialValue: _selectedTechnicians,
                      title: const Text('Assign Technicians'),
                      buttonText: const Text('Select Technicians'),
                      onConfirm: (values) {
                        _selectedTechnicians = values.cast<String>();
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (_titleController.text.isNotEmpty &&
                        _startDate != null &&
                        _endDate != null &&
                        _selectedSite != null &&
                        _selectedTechnicians.isNotEmpty) {
                      await _updatePmv(
                        visit['id'],
                        _titleController.text,
                        _startDate!,
                        _endDate!,
                        _selectedStatus!,
                        _selectedSite!,
                        _selectedTechnicians,
                      );

                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Update'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _updatePmv(
    String pmvId,
    String title,
    DateTime startDate,
    DateTime endDate,
    String status,
    String siteId,
    List<String> technicianIds,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/contract/updateVisitePrev'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          '_id': pmvId,
          'title': title,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'status': status,
          'siteID': siteId,
          'technicians': technicianIds,
        }),
      );

      if (response.statusCode == 200) {
        _loadContractDetails();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Visit updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw 'Failed to update visit';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deletePmv(String pmvId) async {
    try {
      final response = await http.delete(
        Uri.parse(
          'http://10.0.2.2:3000/api/vistepreventive/deleteVisitePrev/$pmvId',
        ),
      );

      if (response.statusCode == 200) {
        await _loadContractDetails(); // Add await here
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Visit deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete visit'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
