import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../../auth/presentation/providers/white_label_notifier.dart';

class LandingPage extends ConsumerStatefulWidget {
  final int initialTab;
  const LandingPage({super.key, this.initialTab = 0});

  @override
  ConsumerState<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends ConsumerState<LandingPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  bool _ocultarSenha = true;
  bool _carregando = false;

  // Paleta Cores Rumo Quiz (verde-teal + laranja) 
  static const _verdePrimario = Color(0xFF0A3D34); // verde escuro base
  static const _verdeAqua = Color(0xFF2D9C8B);     // verde aqua médio
  static const _menta = Color(0xFF82C9BF);          // menta claro
  static const _laranja = Color(0xFFE8831A);        // laranja quente
  static const _pessego = Color(0xFFF0C4A0);        // pêssego pastel
  static const _verdeBg = Color(0xFFE8F5F2);        // fundo verde suave
  static const _laranjaBg = Color(0xFFFFF4EA);      // fundo laranja suave
  static const _cremeBg = Color(0xFFFBFDF8);        // fundo creme
  static const _whatsapp = Color(0xFF25D366);

  // Dados de contato
  static const _email = 'rumoquiz@gmail.com';
  static const _whatsappNumero = '+55 (51) 9 9330-9135';
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    super.dispose();
  }

  void _copiar(String texto, String label) {
    Clipboard.setData(ClipboardData(text: texto));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado!'),
        duration: const Duration(seconds: 2),
        backgroundColor: _verdeAqua,
      ),
    );
  }

  Future<void> _fazerLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _carregando = true);
    try {
      final userModel = await ref
          .read(authDataSourceProvider)
          .loginWithEmailAndPassword(
            _emailCtrl.text.trim(),
            _senhaCtrl.text.trim(),
          );
      await ref
          .read(whiteLabelProvider.notifier)
          .inicializarIdentidade(userModel.institutionId, '');
      if (!mounted) return;
      final role = userModel.role.toLowerCase().trim();
      if (role == 'master') {
        context.go('/master-painel');
      } else if (role == 'admin' || role == 'acess2') {
        context.go('/admin', extra: {'instituicaoId': userModel.institutionId});
      } else {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          final doc = await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(uid)
              .get();
          final isPrimeiro = doc.data()?['primeiroLogin'] as bool? ?? false;
          if (isPrimeiro && mounted) {
            await showDialog(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => AlertDialog(
                title: const Text('Bem-vindo(a)!'),
                content: const Text(
                  'Este é o seu primeiro acesso.\n\nPor segurança, recomendamos '
                  'que você altere sua senha em "Meu Perfil" assim que possível.',
                ),
                actions: [
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Entendido'),
                  ),
                ],
              ),
            );
            await FirebaseFirestore.instance
                .collection('usuarios')
                .doc(uid)
                .update({'primeiroLogin': false});
          }
        }
        if (mounted) context.go('/quiz-selection');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _carregando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarModalRecuperarSenha() {
    final emailCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recuperar Senha'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Digite seu e-mail cadastrado. Enviaremos um link para redefinir sua senha.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Insira seu e-mail' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                ref
                    .read(authNotifierProvider.notifier)
                    .recuperarSenha(emailCtrl.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Link de recuperação enviado!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
  }

  //  BUILD PRINCIPAL
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cremeBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        toolbarHeight: 64,
        automaticallyImplyLeading: false,
        title: Image.asset(
          'assets/images/logo_rumo_quiz.png',
          height: 44,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.quiz, color: _verdePrimario, size: 28),
              SizedBox(width: 8),
              Text(
                'Rumo Quiz',
                style: TextStyle(
                  color: _verdePrimario,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: _laranja,
          indicatorWeight: 3,
          labelColor: _verdePrimario,
          unselectedLabelColor: Colors.grey.shade500,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          tabs: const [
            Tab(icon: Icon(Icons.home_outlined, size: 18), text: 'Início'),
            Tab(icon: Icon(Icons.login_outlined, size: 18), text: 'Acessar'),
            Tab(
              icon: Icon(Icons.contact_support_outlined, size: 18),
              text: 'Contato',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInicio(),
          _buildLogin(),
          _buildContato(),
        ],
      ),
    );
  }

  //  ABA INÍCIO
  
  Widget _buildInicio() {
    final largura = MediaQuery.of(context).size.width;
    final isMobile = largura < 700;
    final hPad = isMobile ? 24.0 : (largura < 1100 ? 64.0 : 120.0);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHero(isMobile, hPad),
          _buildDispositivosSection(isMobile, hPad),
          _buildComoFunciona(isMobile, hPad),
          _buildRecursos(isMobile, hPad),
          _buildFooter(isMobile),
        ],
      ),
    );
  }

  // HERO 

  Widget _buildHero(bool isMobile, double hPad) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_verdePrimario, _verdeAqua],
        ),
      ),
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 72),
      child: Column(
        children: [
          Image.asset(
            'assets/images/logo_rumo_quiz.png',
            height: isMobile ? 80 : 110,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.quiz, size: 90, color: Colors.white),
          ),
          const SizedBox(height: 32),
          Text(
            'Plataforma de Simulados Educacionais',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: isMobile ? 24 : 38,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              'Prepare sua instituição para o sucesso. Questões personalizadas, '
              'gamificação e acompanhamento de desempenho — tudo em um só lugar, '
              'na web e no mobile.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withAlpha(220),
                fontSize: isMobile ? 15 : 17,
                height: 1.7,
              ),
            ),
          ),
          const SizedBox(height: 40),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => _tabController.animateTo(1),
                icon: const Icon(Icons.login),
                label: const Text(
                  'Acessar a Plataforma',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _laranja,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _tabController.animateTo(2),
                icon: const Icon(Icons.chat_outlined),
                label: const Text(
                  'Fale Conosco',
                  style: TextStyle(fontSize: 15),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54, width: 1.5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 48),
          // badges web + mobile
          Wrap(
            spacing: 24,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              _buildBadge(Icons.computer_outlined, 'Acesso Web'),
              _buildBadge(Icons.phone_android_outlined, 'App Mobile'),
              _buildBadge(Icons.palette_outlined, 'White-label'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(60)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _pessego, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // SEÇÃO DISPOSITIVOS

  Widget _buildDispositivosSection(bool isMobile, double hPad) {
    return Container(
      color: _cremeBg,
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 72),
      child: Column(
        children: [
          const Text(
            'Disponível na Web e no Mobile (Android)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: _verdePrimario,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Acesse de qualquer dispositivo, sem configuração adicional.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
          ),
          const SizedBox(height: 48),
          isMobile
              ? Column(
                  children: [
                    _buildDispositivoCard(
                      icone: Icons.computer_outlined,
                      titulo: 'Navegador Web',
                      descricao:
                          'Acesse diretamente pelo navegador, sem instalação. '
                          'Interface adaptada para telas grandes com painel completo.',
                      cor: _verdeAqua,
                      mockup: _buildBrowserMockup(_screenshot('assets/images/screenshot_home_estudante.png', _buildPlaceholder())),
                    ),
                    const SizedBox(height: 32),
                    _buildDispositivoCard(
                      icone: Icons.phone_android_outlined,
                      titulo: 'App Mobile',
                      descricao:
                          'Interface otimizada para smartphones. '
                          'Realize simulados onde estiver, de forma rápida e prática.',
                      cor: _laranja,
                      mockup: _buildPhoneMockup(_screenshot('assets/images/screenshot_mobile_quiz.png', _buildPlaceholder())),
                    ),
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildDispositivoCard(
                          icone: Icons.computer_outlined,
                          titulo: 'Navegador Web',
                          descricao:
                              'Acesse diretamente pelo navegador, sem instalação. '
                              'Interface adaptada para telas grandes com painel completo.',
                          cor: _verdeAqua,
                          mockup:
                              _buildBrowserMockup(_screenshot('assets/images/screenshot_home_estudante.png', _buildPlaceholder())),
                        ),
                      ),
                      const SizedBox(width: 28),
                      Expanded(
                        child: _buildDispositivoCard(
                          icone: Icons.phone_android_outlined,
                          titulo: 'App Mobile',
                          descricao:
                              'Interface otimizada para smartphones. '
                              'Realize simulados onde estiver, de forma rápida e prática.',
                          cor: _laranja,
                          mockup: _buildPhoneMockup(_screenshot('assets/images/screenshot_mobile_quiz.png', _buildPlaceholder())),
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildDispositivoCard({
    required IconData icone,
    required String titulo,
    required String descricao,
    required Color cor,
    required Widget mockup,
  }) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withAlpha(40)),
        boxShadow: [
          BoxShadow(
            color: cor.withAlpha(20),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: cor.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icone, color: cor, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            titulo,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: _verdePrimario,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            descricao,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 24),
          mockup,
        ],
      ),
    );
  }

  // COMO FUNCIONA 

  Widget _buildComoFunciona(bool isMobile, double hPad) {
    return Column(
      children: [
        Container(
          color: _verdeBg,
          padding: EdgeInsets.fromLTRB(hPad, 64, hPad, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Como Funciona',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: _verdePrimario,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Três etapas para transformar o aprendizado da sua instituição.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 15),
              ),
            ],
          ),
        ),
        _buildPassoSection(
          numero: 1,
          titulo: 'Configuração Administrativa',
          descricao:
              'O administrador cadastra categorias de questões, cria o banco de '
              'perguntas personalizado para a instituição e configura as regras '
              'de pontuação e gamificação.',
          bgColor: _verdeBg,
          hPad: hPad,
          isMobile: isMobile,
          mockup: _buildBrowserMockup(_screenshot('assets/images/screenshot_admin_categorias.png', _buildPlaceholder())),
          mockupNaDireita: true,
        ),
        _buildPassoSection(
          numero: 2,
          titulo: 'Realização do Simulado',
          descricao:
              'O aluno acessa pelo celular ou navegador, escolhe a categoria e '
              'responde as questões dentro do tempo determinado. A interface é '
              'intuitiva e funciona perfeitamente em qualquer dispositivo.',
          bgColor: _laranjaBg,
          hPad: hPad,
          isMobile: isMobile,
          mockup: _buildPhoneMockup(_screenshot('assets/images/screenshot_mobile_quiz.png', _buildPlaceholder())),
          mockupNaDireita: false,
        ),
        _buildPassoSection(
          numero: 3,
          titulo: 'Resultado e Evolução',
          descricao:
              'Ao finalizar, o aluno recebe o resultado detalhado com acertos, '
              'erros e pontuação acumulada. O histórico completo fica disponível '
              'para acompanhar a evolução ao longo do tempo.',
          bgColor: _verdeBg,
          hPad: hPad,
          isMobile: isMobile,
          mockup: _buildBrowserMockup(_screenshot('assets/images/screenshot_resultado_simulado.png', _buildPlaceholder())),
          mockupNaDireita: true,
        ),
      ],
    );
  }

  Widget _buildPassoSection({
    required int numero,
    required String titulo,
    required String descricao,
    required Color bgColor,
    required double hPad,
    required bool isMobile,
    required Widget mockup,
    required bool mockupNaDireita,
  }) {
    final textPart = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _laranja,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Center(
            child: Text(
              '$numero',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: _verdePrimario,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          descricao,
          style: TextStyle(
            fontSize: 15,
            color: Colors.grey.shade700,
            height: 1.75,
          ),
        ),
      ],
    );

    final mockupPart = Center(child: mockup);

    return Container(
      color: bgColor,
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 60),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textPart,
                const SizedBox(height: 40),
                mockupPart,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: mockupNaDireita
                  ? [
                      Expanded(child: textPart),
                      const SizedBox(width: 64),
                      Expanded(child: mockupPart),
                    ]
                  : [
                      Expanded(child: mockupPart),
                      const SizedBox(width: 64),
                      Expanded(child: textPart),
                    ],
            ),
    );
  }

  // RECURSOS

  Widget _buildRecursos(bool isMobile, double hPad) {
    return Container(
      color: _verdePrimario,
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 72),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Por que usar o Rumo Quiz?',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Recursos pensados para gestores, professores e alunos.',
            style: TextStyle(color: _menta, fontSize: 15),
          ),
          const SizedBox(height: 40),
          Wrap(
            spacing: 28,
            runSpacing: 20,
            children: [
              _buildRecursoItem(
                Icons.category_outlined,
                'Questões personalizadas por categoria e assunto',
              ),
              _buildRecursoItem(
                Icons.stars_outlined,
                'Gamificação com pontuação e ranking',
              ),
              _buildRecursoItem(
                Icons.history_outlined,
                'Histórico completo de simulados realizados',
              ),
              _buildRecursoItem(
                Icons.devices_outlined,
                'Web(sem instalação) e mobile (Android)',
              ),
              _buildRecursoItem(
                Icons.palette_outlined,
                'Identidade visual personalizada (white-label)',
              ),
              _buildRecursoItem(
                Icons.analytics_outlined,
                'Painel administrativo com indicadores',
              ),
              _buildRecursoItem(
                Icons.people_outline,
                'Gestão completa de usuários e acessos',
              ),
              _buildRecursoItem(
                Icons.message_outlined,
                'Mensagens motivacionais ao fim do simulado',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecursoItem(IconData icone, String texto) {
    return SizedBox(
      width: 290,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _laranja.withAlpha(40),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icone, color: _pessego, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: Colors.white.withAlpha(220),
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SCREENSHOT Auxiliar
  // Tenta carregar asset real; usa widget Flutter como fallback se não encontrar.
  Widget _screenshot(String assetPath, Widget fallback) {
    return Image.asset(
      assetPath,
      fit: BoxFit.fitWidth,
      alignment: Alignment.topCenter,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  // FOOTER 

  Widget _buildFooter(bool isMobile) {
    return Container(
      color: const Color(0xFF061F1A),
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 36),
      child: Column(
        children: [
          Image.asset(
            'assets/images/logo_rumo_quiz_sem_slogan.png',
            height: 34,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Text(
              'Rumo Quiz',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => _tabController.animateTo(0),
                child: Text(
                  'Início',
                  style: TextStyle(color: _menta.withAlpha(200)),
                ),
              ),
              Text('•', style: TextStyle(color: Colors.white.withAlpha(60))),
              TextButton(
                onPressed: () => _tabController.animateTo(1),
                child: Text(
                  'Acessar',
                  style: TextStyle(color: _menta.withAlpha(200)),
                ),
              ),
              Text('•', style: TextStyle(color: Colors.white.withAlpha(60))),
              TextButton(
                onPressed: () => _tabController.animateTo(2),
                child: Text(
                  'Contato',
                  style: TextStyle(color: _menta.withAlpha(200)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '© ${DateTime.now().year} Rumo Quiz — Todos os direitos reservados.',
            style: TextStyle(color: Colors.white.withAlpha(100), fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  //  DEVICE MOCKUPS — FRAME
  
  Widget _buildBrowserMockup(Widget content) {
    return Container(
      width: 638,
      height: 480,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(35),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Barra de título — estilo Windows
          Container(
            height: 28,
            color: const Color(0xFFDEDEDE),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Icon(Icons.language_outlined, size: 13, color: Color(0xFF555555)),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'rumoquiz.com.br',
                    style: TextStyle(fontSize: 11, color: Color(0xFF444444)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _winBtn(Icons.remove, const Color(0xFF666666)),
                _winBtn(Icons.crop_square_outlined, const Color(0xFF666666)),
                _winBtn(Icons.close, Colors.red),
              ],
            ),
          ),
          // Barra de endereço
          Container(
            height: 24,
            color: const Color(0xFFF2F2F2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: Colors.grey.shade300, width: 0.5),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, size: 9, color: Colors.grey),
                  const SizedBox(width: 4),
                  const Text(
                    'rumoquiz.com.br',
                    style: TextStyle(fontSize: 9, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _buildPhoneMockup(Widget content) {
    return Container(
      width: 189,
      height: 396,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(29),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(60),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 12, 7, 8),
        child: Column(
          children: [
            // Notch
            Container(
              width: 60,
              height: 8,
              decoration: BoxDecoration(
                color: const Color(0xFF0D0D1A),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _winBtn(IconData icon, Color color) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Icon(icon, size: 12, color: color),
      );

  Widget _buildPlaceholder() => Container(
        color: _verdeBg,
        child: const Center(
          child: Icon(Icons.image_outlined, color: _menta, size: 32),
        ),
      );


  //  ABA ACESSAR (LOGIN)

  Widget _buildLogin() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth > 484
            ? 420.0
            : (constraints.maxWidth - 64).clamp(280.0, 420.0);

        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: SizedBox(
              width: contentWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/images/logo_rumo_quiz.png',
                      height: 90,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.school, size: 70, color: _verdePrimario),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Acesse sua conta',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _verdePrimario,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Entre com o e-mail e senha cadastrados pela sua instituição.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                  const SizedBox(height: 36),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'E-mail',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? 'Insira seu e-mail' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _senhaCtrl,
                          obscureText: _ocultarSenha,
                          decoration: InputDecoration(
                            labelText: 'Senha',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _ocultarSenha
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () => setState(
                                () => _ocultarSenha = !_ocultarSenha,
                              ),
                            ),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? 'Insira sua senha' : null,
                          onFieldSubmitted: (_) => _fazerLogin(),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _mostrarModalRecuperarSenha,
                            child: const Text('Esqueci minha senha'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _carregando
                        ? const Center(
                            key: ValueKey('loading'),
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: CircularProgressIndicator(color: _verdeAqua),
                            ),
                          )
                        : FilledButton(
                            key: const ValueKey('btn'),
                            onPressed: _fazerLogin,
                            style: FilledButton.styleFrom(
                              backgroundColor: _verdePrimario,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Entrar',
                              style: TextStyle(fontSize: 16),
                            ),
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

  //  ABA CONTATO

  Widget _buildContato() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Entre em contato',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: _verdePrimario,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Para suporte técnico, parcerias ou mais informações sobre a '
                'plataforma Rumo Quiz, utilize os canais abaixo.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 15,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 48),
              _buildContatoCard(
                icone: Icons.email_outlined,
                titulo: 'E-mail',
                valor: _email,
                cor: _verdeAqua,
                onCopiar: () => _copiar(_email, 'E-mail'),
              ),
              const SizedBox(height: 16),
              _buildContatoCard(
                icone: Icons.chat_outlined,
                titulo: 'WhatsApp',
                valor: _whatsappNumero,
                cor: _whatsapp,
                onCopiar: () => _copiar(_whatsappNumero, 'Número'),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _verdeBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _menta.withAlpha(120)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time_outlined,
                      color: _verdeAqua,
                      size: 20,
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Atendimento: Segunda a Sexta, das 9h às 18h',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              const Divider(),
              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 18, color: Colors.grey),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'O Rumo Quiz é uma plataforma white-label. Entre em contato '
                      'para conhecer os planos e implantar na sua instituição.',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContatoCard({
    required IconData icone,
    required String titulo,
    required String valor,
    required Color cor,
    required VoidCallback onCopiar,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: cor.withAlpha(25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icone, color: cor, size: 24),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  valor,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: 'Copiar',
            child: IconButton(
              onPressed: onCopiar,
              icon: const Icon(Icons.copy_outlined, size: 20),
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }
}
