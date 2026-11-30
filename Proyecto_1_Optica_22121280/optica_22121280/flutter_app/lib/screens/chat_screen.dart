import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../models/models.dart';
import '../widgets/common.dart';

class ChatScreen extends StatefulWidget {
  final ApiClient api;
  final VoidCallback onRecommend;
  const ChatScreen({super.key, required this.api, required this.onRecommend});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final message = TextEditingController();
  final folio = TextEditingController();
  final scroll = ScrollController();
  final List<Json> messages = [];
  Json conversationContext = {};
  bool busy = false;
  String? error;

  @override
  void dispose() {
    message.dispose();
    folio.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send([String? example]) async {
    final text = (example ?? message.text).trim();
    if (busy || text.isEmpty) return;
    if (text.length > 1000) {
      setState(() => error = 'Escribe hasta 1000 caracteres por mensaje.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.api.conversar(
        text,
        folio: folio.text,
        contexto: conversationContext,
      );
      if (!mounted) return;
      setState(() {
        messages.add({'usuario': text});
        messages.add(response);
        conversationContext = Map<String, dynamic>.from(
          response['contexto'] as Map? ?? const {},
        );
        message.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(
            scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void clearConversation() {
    setState(() {
      messages.clear();
      conversationContext = {};
      folio.clear();
      message.clear();
      error = null;
    });
  }

  Widget bubble(Json item, {bool latest = false}) {
    final user = item.containsKey('usuario');
    final sources = item['fuentes'] as List? ?? [];
    final paquetes = (item['datos'] as Map?)?['paquetes'] as List? ?? [];
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 760),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: user
              ? Theme.of(context).colorScheme.primaryContainer
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user ? 'Tú' : 'Asistente Lúmina',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            SelectionArea(
              child: Text((item['usuario'] ?? item['respuesta']) as String),
            ),
            if (item['modo_respuesta'] == 'llm_rag')
              for (final paquete in paquetes)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    '${paquete['nombre']} · ${paquete['precio']} MXN'
                    '${paquete['disponible'] == false ? ' · Agotado' : ''}',
                  ),
                ),
            for (final source in sources)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Fuente: ${source['titulo']}'
                  '${source['version'] == 'actual' ? '' : ' · v${source['version']}'}',
                ),
              ),
            for (final source in sources)
              if (source['url'] is String)
                Text(
                  source['url'] as String,
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
            if (item['accion'] == 'abrir_recomendador')
              TextButton.icon(
                onPressed: widget.onRecommend,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Completar mi perfil'),
              ),
            if (latest && !user)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final suggestion
                        in (item['sugerencias'] as List? ?? [])
                            .whereType<String>()
                            .take(4))
                      ActionChip(
                        label: Text(suggestion),
                        onPressed: busy ? null : () => send(suggestion),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typing = View.of(context).viewInsets.bottom > 0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tu asistente de óptica',
                      style: TextStyle(
                        fontSize: typing ? 21 : 28,
                        color: ink,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Limpiar conversación',
                    onPressed: busy ? null : clearConversation,
                    icon: const Icon(Icons.chat_bubble_outline),
                  ),
                ],
              ),
              if (!typing) ...[
                const SizedBox(height: 4),
                const Text('Lentes, salud visual, catálogo y folios.'),
                const SizedBox(height: 8),
                TextField(
                  controller: folio,
                  enabled: !busy,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Folio de referencia (opcional)',
                    hintText: 'Pega el UUID de tu solicitud',
                    isDense: true,
                    suffixIcon: folio.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Borrar referencia escrita',
                            onPressed: busy
                                ? null
                                : () => setState(folio.clear),
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                ),
              ],
              if (conversationContext['folio'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Referencia activa: ${conversationContext['folio']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Olvidar referencia',
                        visualDensity: VisualDensity.compact,
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                conversationContext.remove('folio');
                                conversationContext.remove('pendiente');
                                folio.clear();
                              }),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                ),
              if (!typing && messages.isEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final text in [
                      '¿Qué es el cilindro?',
                      'Qué paquetes ofrecen',
                      'Quiero rastrear mi orden',
                      'Cuál es el más barato',
                    ])
                      ActionChip(
                        label: Text(text),
                        onPressed: busy ? null : () => send(text),
                      ),
                  ],
                ),
              ],
              Expanded(
                child: messages.isEmpty
                    ? const SizedBox.shrink()
                    : ListView.builder(
                        controller: scroll,
                        itemCount: messages.length,
                        itemBuilder: (_, i) => bubble(
                          messages[i],
                          latest: i == messages.length - 1,
                        ),
                      ),
              ),
              if (busy)
                const LinearProgressIndicator(
                  semanticsLabel: 'Consultando asistente',
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: message,
                      enabled: !busy,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Mensaje',
                        counterText: '',
                      ),
                      onSubmitted: (_) => send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Enviar mensaje',
                    onPressed: busy ? null : () => send(),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
