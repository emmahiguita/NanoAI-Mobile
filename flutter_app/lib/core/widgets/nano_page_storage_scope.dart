import 'package:flutter/widgets.dart';

/// Separa el almacenamiento de un subárbol del estado de su contenedor.
/// Úsalo dentro de un panel plegable con PageStorageKey para que sus controles
/// desplazables no compartan la entrada booleana de la expansión.
class NanoPageStorageScope extends StatefulWidget {
  const NanoPageStorageScope({super.key, required this.child});

  final Widget child;

  @override
  State<NanoPageStorageScope> createState() => _NanoPageStorageScopeState();
}

class _NanoPageStorageScopeState extends State<NanoPageStorageScope> {
  final _bucket = PageStorageBucket();

  @override
  Widget build(BuildContext context) =>
      PageStorage(bucket: _bucket, child: widget.child);
}
