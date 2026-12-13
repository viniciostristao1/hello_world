/// Os seis continentes do botão Continentes. A América do Norte inclui a Central e o Caribe.
enum Continente {
  americaSul('americaSul', 'América do Sul'),
  americaNorte('americaNorte', 'América do Norte'),
  africa('africa', 'África'),
  europa('europa', 'Europa'),
  oceania('oceania', 'Oceania'),
  asia('asia', 'Ásia');

  const Continente(this.chave, this.nome);

  /// Chave em `assets/mundo.json` (`cv`), definida em `scripts/gerar_mapa.py` (`VISTAS`).
  final String chave;
  final String nome;
}
