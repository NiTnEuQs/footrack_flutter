import "dart:typed_data";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/database/player_photo_store.dart";
import "package:image_picker/image_picker.dart";
import "package:footrack_front/enums/player_roles_enum.dart";
import "package:footrack_front/enums/player_status_enum.dart";
import "package:footrack_front/extensions/date_extensions.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/utils/pickers.dart";

class AlertPlayer extends ConsumerStatefulWidget {
  const AlertPlayer({
    super.key,
    this.player,
  });

  final Player? player;

  @override
  ConsumerState<AlertPlayer> createState() => _AlertPlayerState();
}

class _AlertPlayerState extends ConsumerState<AlertPlayer> {
  final TextEditingController _playerNameController = TextEditingController();
  final TextEditingController _playerBirthdateController =
      TextEditingController();

  PlayerRoleEnum? _playerRole;
  PlayerStatusEnum? _playerStatus;
  DateTime? _birthdatePicked;
  String? _photoUrl;
  Uint8List? _photoBytes;
  String? _createdId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _playerRole = widget.player.getRole();
    _playerStatus = widget.player.getStatus();
    _birthdatePicked = widget.player.getBirthDate();

    _playerNameController.text = widget.player.getName();
    _playerBirthdateController.text = _birthdatePicked.format();
    _photoUrl = widget.player.getPhotoUrl();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 72,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _photoBytes = bytes);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible de lire la photo")),
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final player = Player()
      ..name = _playerNameController.value.text
      ..birthdate = _birthdatePicked.toTimestamp()
      ..role = _playerRole?.name
      ..status = _playerStatus?.name
      ..photoUrl =
          _photoBytes == null ? _photoUrl : widget.player.getPhotoUrl();

    final clubId = ref.read(clubChoseProvider)?.id;
    final seasonId = ref.read(seasonChoseProvider)?.id;
    try {
      var playerId = widget.player?.id ?? _createdId;
      if (playerId != null) {
        await ref
            .read(dbProvider)
            .editPlayer(clubId, seasonId, playerId, player);
      } else {
        playerId =
            await ref.read(dbProvider).addNewPlayer(clubId, seasonId, player);
        _createdId = playerId;
      }

      final bytes = _photoBytes;
      if (bytes != null &&
          playerId != null &&
          clubId != null &&
          seasonId != null) {
        final url = await const PlayerPhotoStore().upload(
          clubId: clubId,
          seasonId: seasonId,
          playerId: playerId,
          bytes: bytes,
        );
        player.photoUrl = url;
        await ref
            .read(dbProvider)
            .editPlayer(clubId, seasonId, playerId, player);
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'enregistrer le joueur")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
          widget.player != null ? "Modifier le joueur" : "Ajouter un joueur"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: _saving ? null : _pickPhoto,
              customBorder: const CircleBorder(),
              child: PlayerPhoto(
                photoUrl: _photoBytes == null ? _photoUrl : null,
                imageBytes: _photoBytes,
                size: 72,
              ),
            ),
            TextButton(
              onPressed: _saving ? null : _pickPhoto,
              child: Text(_photoUrl == null && _photoBytes == null
                  ? "Ajouter une photo"
                  : "Changer la photo"),
            ),
            if (_photoUrl != null || _photoBytes != null)
              TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                          _photoUrl = null;
                          _photoBytes = null;
                        }),
                child: const Text("Retirer la photo"),
              ),
            Row(
              children: [
                const Icon(Icons.abc),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: TextFormField(
                    controller: _playerNameController,
                    decoration: const InputDecoration(
                      hintText: "Nom du joueur",
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.calendar_month),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: TextFormField(
                    controller: _playerBirthdateController,
                    decoration: const InputDecoration(
                      hintText: "Date de naissance",
                    ),
                    readOnly: true,
                    onTap: () {
                      ref.read(datePicker(context).future).then((d) {
                        if (d != null) {
                          _birthdatePicked = d;
                          _playerBirthdateController.text = d.format();
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.label_important, color: Colors.amber),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: DropdownButton(
                    isExpanded: true,
                    value: _playerRole,
                    items: List<PlayerRoleEnum>.from(PlayerRoleEnum.values)
                        .map<DropdownMenuItem<PlayerRoleEnum>>(
                            (PlayerRoleEnum value) {
                      return DropdownMenuItem<PlayerRoleEnum>(
                        value: value,
                        child: Text(value.format()),
                      );
                    }).toList(),
                    onChanged: (PlayerRoleEnum? value) {
                      setState(() {
                        _playerRole = value;
                      });
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.add_circle, color: Colors.lightGreen),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: DropdownButton(
                    isExpanded: true,
                    value: _playerStatus,
                    items: List<PlayerStatusEnum>.from(PlayerStatusEnum.values)
                        .map<DropdownMenuItem<PlayerStatusEnum>>(
                            (PlayerStatusEnum value) {
                      return DropdownMenuItem<PlayerStatusEnum>(
                        value: value,
                        child: Text(value.format()),
                      );
                    }).toList(),
                    onChanged: (PlayerStatusEnum? value) {
                      setState(() {
                        _playerStatus = value;
                      });
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        if (widget.player != null)
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);

              showDialog(
                context: context,
                builder: (context) {
                  return Consumer(
                    builder:
                        (BuildContext context, WidgetRef ref, Widget? child) {
                      return AlertDialog(
                        title: const Text(
                            "Êtes-vous sûr de vouloir supprimer le joueur ?"),
                        content: Text(widget.player!.getName()),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text("Annuler"),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              ref.read(dbProvider).removePlayer(
                                    ref.watch(clubChoseProvider)?.id,
                                    ref.watch(seasonChoseProvider)?.id,
                                    widget.player!.id,
                                  );

                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                            child: const Text("Supprimer"),
                          ),
                        ],
                      );
                    },
                  );
                },
              );
            },
            style: ElevatedButton.styleFrom(
              foregroundColor: Colors.redAccent,
            ),
            child: const Text("Supprimer"),
          ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(widget.player != null ? "Modifier" : "Ajouter"),
        ),
      ],
    );
  }
}
