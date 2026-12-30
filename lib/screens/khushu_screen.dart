import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/khushu.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/top_bar.dart';

/// A long goal, taken a step or two at a time.
class KhushuScreen extends StatefulWidget {
  const KhushuScreen({super.key});

  @override
  State<KhushuScreen> createState() => _KhushuScreenState();
}

class _KhushuScreenState extends State<KhushuScreen> {
  final _own = TextEditingController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _add() {
    final text = _own.text.trim();
    if (text.isEmpty) return;
    final store = Store.instance;
    store.khushuOwn = [...store.khushuOwn, text];
    Insider.instance.count('goal_step');
    _own.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('الخشوع في الصلاة'),
        actions: const [FeedbackButton()],
      ),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: Store.revision,
          builder: (context, _, _) {
            final store = Store.instance;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'ابدأ بخطوة أو اتنين، هتظهرلك وقت الصلاة. ولما تسهل عليك زوّد.',
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
                const SizedBox(height: 12),
                for (final (id, title, from) in khushuSteps)
                  _step(
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(title),
                      subtitle: Text(from),
                      value: store.khushu.contains(id),
                      onChanged: (on) {
                        final chosen = store.khushu;
                        on == true ? chosen.add(id) : chosen.remove(id);
                        store.khushu = chosen;
                        if (on == true) Insider.instance.count('goal_step');
                      },
                    ),
                  ),
                for (final (i, text) in store.khushuOwn.indexed)
                  _step(
                    ListTile(
                      title: Text(text),
                      subtitle: const Text('خطوتك'),
                      trailing: IconButton(
                        tooltip: 'امسح',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            store.khushuOwn = [...store.khushuOwn]..removeAt(i),
                      ),
                    ),
                  ),
                TextField(
                  controller: _own,
                  maxLength: 80,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    counterText: '',
                    labelText: 'خطوة من عندك',
                    suffixIcon: IconButton(
                      tooltip: 'ضيفها',
                      icon: const Icon(Icons.add),
                      onPressed: _add,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _step(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SoftCard(child: child),
  );
}
