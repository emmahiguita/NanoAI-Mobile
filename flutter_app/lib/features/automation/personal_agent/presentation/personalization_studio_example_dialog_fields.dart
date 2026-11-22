part of 'personalization_studio_screen.dart';

extension _ExampleEditDialogFields on _ExampleEditDialogState {
  Widget _buildIncomingVariantsSection(Color cyan, bool isDark, NanoColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _label('VARIANTES EQUIVALENTES'),
            const Spacer(),
            InkWell(
              onTap: () =>
                  setState(() => _inVarCtrls.add(TextEditingController())),
              child: Text(
                '+ Variante',
                style: TextStyle(
                  fontSize: 9.5,
                  color: cyan,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        for (int i = 0; i < _inVarCtrls.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2.5),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inVarCtrls[i],
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark ? Colors.white : colors.onSurface,
                    ),
                    decoration: _dec('Variante #${i + 1}'),
                  ),
                ),
                if (_inVarCtrls.length > 1)
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 12,
                      color: isDark ? Colors.white54 : colors.onSurfaceVariant,
                    ),
                    onPressed: () =>
                        setState(() => _inVarCtrls.removeAt(i).dispose()),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 18, height: 18),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildResponsesSection(Color green) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _label('RESPUESTAS POSIBLES'),
            const Spacer(),
            InkWell(
              onTap: () => setState(() {
                _respCtrls.add(TextEditingController());
                _respTones.add('cotidiana');
                _respActives.add(true);
              }),
              child: Text(
                '+ Respuesta',
                style: TextStyle(fontSize: 9.5, color: green, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        for (int i = 0; i < _respCtrls.length; i++) _respItem(i),
      ],
    );
  }

  Widget _respItem(int i) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final green = NanoTextColors.forText(const Color(0xFF00E676), colors);

    return Container(
      margin: const EdgeInsets.only(bottom: 3.5),
      padding: const EdgeInsets.all(4.5),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0x0EFFFFFF)
            : colors.surfaceVariant.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0x22FFFFFF) : colors.outline,
          width: 0.6,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '#${i + 1}',
                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: green),
              ),
              const Spacer(),
              InkWell(
                onTap: () => setState(() => _respActives[i] = !_respActives[i]),
                child: Text(
                  _respActives[i] ? 'Activo ✓' : 'Inactivo',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: _respActives[i]
                        ? green
                        : (isDark ? Colors.white38 : colors.onSurfaceVariant),
                  ),
                ),
              ),
              if (_respCtrls.length > 1) ...[
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => setState(() {
                    _respCtrls.removeAt(i).dispose();
                    _respTones.removeAt(i);
                    _respActives.removeAt(i);
                  }),
                  child: const Icon(Icons.delete_outline, size: 11, color: Colors.redAccent),
                ),
              ],
            ],
          ),
          const SizedBox(height: 1.5),
          TextField(
            controller: _respCtrls[i],
            maxLines: 2,
            minLines: 1,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? Colors.white : colors.onSurface,
            ),
            decoration: _dec('Respuesta posible #${i + 1}'),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) {
    final colors = NanoThemeExtension.of(context).colors;
    return Text(
      text,
      style: TextStyle(
        fontSize: 8,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
        color: colors.textSecondary,
      ),
    );
  }

  InputDecoration _dec(String hint) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final side = BorderSide(
      color: isDark ? const Color(0x22FFFFFF) : colors.outline,
      width: 0.7,
    );
    final radius = BorderRadius.circular(6);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 9,
        color: isDark ? Colors.white24 : colors.onSurfaceVariant,
      ),
      filled: true,
      fillColor: isDark
          ? const Color(0x0BFFFFFF)
          : colors.surfaceVariant.withValues(alpha: 0.85),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
      border: OutlineInputBorder(borderRadius: radius, borderSide: side),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: side),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0x8000E676), width: 0.7),
      ),
    );
  }
}
