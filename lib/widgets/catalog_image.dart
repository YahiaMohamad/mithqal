import 'package:flutter/material.dart';

import '../services/catalog.dart';

/// A catalogue picture: the downloaded copy, else the bundled one, else it is
/// fetched and shown when it arrives.
class CatalogImage extends StatefulWidget {
  const CatalogImage(this.path, {super.key, this.width, this.height});

  final String path;
  final double? width, height;

  @override
  State<CatalogImage> createState() => _CatalogImageState();
}

class _CatalogImageState extends State<CatalogImage> {
  bool _asked = false;

  Widget _missing() {
    if (!_asked) {
      _asked = true;
      CatalogRepo.fetchImage(widget.path).then((ok) {
        if (ok && mounted) setState(() {});
      });
    }
    return SizedBox(width: widget.width, height: widget.height);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.path.isEmpty) {
      return SizedBox(width: widget.width, height: widget.height);
    }
    final file = CatalogRepo.cached(widget.path);
    return file != null
        ? Image.file(
            file,
            width: widget.width,
            height: widget.height,
            errorBuilder: (_, __, ___) => _missing(),
          )
        : Image.asset(
            'assets/catalog/${widget.path}',
            width: widget.width,
            height: widget.height,
            errorBuilder: (_, __, ___) => _missing(),
          );
  }
}
