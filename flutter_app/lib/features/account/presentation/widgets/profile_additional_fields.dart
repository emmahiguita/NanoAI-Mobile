import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../controllers/profile_editor_draft.dart';
import 'nano_glass_field.dart';
import 'profile_birth_date_field.dart';
import 'profile_choice_field.dart';
import 'profile_location_fields.dart';

/// Conserva todos los datos opcionales del modelo sin recargar el formulario inicial.
class ProfileAdditionalFields extends StatefulWidget {
  const ProfileAdditionalFields({super.key, required this.draft});
  final ProfileEditorDraft draft;
  @override
  State<ProfileAdditionalFields> createState() => _ProfileAdditionalFieldsState();
}

class _ProfileAdditionalFieldsState extends State<ProfileAdditionalFields> {
  /// Todos los controles pertenecen al borrador del editor y se guardan juntos.
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return ExpansionTile(
      title: const Text('Más información personal'),
      subtitle: const Text('Datos opcionales'),
      maintainState: true,
      tilePadding: EdgeInsets.zero,
      children: [
        ProfileBirthDateField(value: draft.birthDate,
          onChanged: (value) => setState(() => draft.birthDate = value)),
        ProfileChoiceField(label: 'Género', value: draft.gender,
          icon: CupertinoIcons.person,
          options: const ['Masculino', 'Femenino', 'No binario', 'Prefiero no decir'],
          onChanged: (value) => setState(() => draft.gender = value)),
        const SizedBox(height: 12),
        NanoGlassField(controller: draft.phone, label: 'Teléfono',
          keyboardType: TextInputType.phone, prefixIcon: CupertinoIcons.phone),
        const SizedBox(height: 16),
        ProfileLocationFields(countryController: draft.country,
          stateController: draft.region, cityController: draft.city,
          addressController: draft.address),
      ],
    );
  }
}