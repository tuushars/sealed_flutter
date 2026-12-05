import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sealed_ui/sealed_ui.dart';

import '../services/vault_repository.dart';
import '../store/vault_item.dart';

class PhotoTile extends StatefulWidget {
  const PhotoTile({
    super.key,
    required this.item,
    required this.repository,
    required this.open,
  });

  final VaultItem item;
  final VaultRepository repository;
  final VoidCallback open;

  @override
  State<PhotoTile> createState() => PhotoTileState();
}

class PhotoTileState extends State<PhotoTile> {
  MemoryImage? _image;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final bytes = await widget.repository
        .thumbnail(widget.item)
        .onError((_, _) => null);
    if (bytes != null && mounted) setState(() => _image = MemoryImage(bytes));
  }

  @override
  void dispose() {
    final image = _image;
    if (image != null) unawaited(image.evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SealedPress(
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _image == null
                  ? const Icon(Icons.image_outlined)
                  : Image(
                      image: _image!,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                widget.item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
