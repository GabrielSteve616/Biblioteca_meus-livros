# Minha Biblioteca — coleção física

Aplicativo Android para catalogar livros, mangás e HQs que você possui. Os dados e as fotos ficam no dispositivo. Não há pesquisa na internet nem leitor de livros digitais.

## Como importar a coleção

1. Copie sua planilha `.xlsx` ou `.xls` e o ZIP com as fotos para o celular.
2. Abra o aplicativo, toque em **Adicionar → Importar planilha e fotos** e selecione os dois arquivos.
3. Confira a prévia e toque em **Adicionar à biblioteca**.
4. O aplicativo informa quantos livros e fotos foram importados, quantos livros já existiam e quais fotos não puderam ser associadas.

A primeira linha de cabeçalho reconhecida deve conter **Título** (também são aceitos Nome, Livro e Obra). As demais colunas são opcionais: **Autor(es), Editora, Sinopse detalhada, Gênero literário, Ano de publicação original, Número de páginas, Série ou coleção, Volume, Idioma e Nome da imagem renomeada**. O modelo atual também inclui Número e Miniatura da capa; a imagem usada pelo aplicativo vem do ZIP.

Na coluna **Tipo**, escolha **Livro**, **Quadrinho** ou **Mangá**. A importação preenche os filtros **Livros**, **Quadrinhos** e **Mangás** da biblioteca. O cabeçalho **Categoria** também é aceito em planilhas anteriores. Nas novas entradas com o tipo em branco, o padrão é **Livros**.

Na coluna **Nome do arquivo**, **Nome da imagem renomeada** ou **Foto**, coloque o nome da capa, por exemplo `foto01.jpg`. O arquivo pode estar em uma pasta dentro do ZIP. Se a coluna estiver em branco, a importação procura uma capa com o nome do título. A coluna opcional **Nome original do arquivo** permite reconhecer capas renomeadas. A comparação ignora diferenças de maiúsculas, acentos e pontuação. O relatório mostra os nomes esperados quando a correspondência fica ambígua ou a capa está ausente.

A planilha pode ser importada sem ZIP e as fotos podem ser acrescentadas posteriormente repetindo a importação com o ZIP. Para edições com os mesmos dados de título, autor, série e volume, use nomes de foto diferentes e mantenha esses nomes nas próximas importações. Quando o conteúdo da foto no ZIP muda, a capa é atualizada. A importação preserva situação de leitura, anotações, página marcada e favoritos, além dos itens ausentes na planilha.

Os limites atuais são 30 MB para a planilha, 128 MB para o ZIP, 10 MB por foto e 10 mil itens por importação. A planilha e o ZIP em `banco de dados` foram verificados com as 80 edições e suas capas.

## APK e validação

O APK arm64 está em `build/app/outputs/flutter-apk/app-release.apk`. Apesar do nome, usa assinatura de depuração e é uma versão de testes. Não houve teste em um Galaxy A16 conectado.

```powershell
$env:JAVA_HOME = 'C:\Walkman-tools\java\jdk-17.0.21+9'
$env:ANDROID_HOME = 'C:\Walkman-tools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:Path = "C:\Walkman-tools\flutter\bin;$env:JAVA_HOME\bin;$env:Path"
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

## Minha leitura

Abra um livro e toque no ícone de marcador, livro aberto ou visto ao lado dos dados para salvar a situação de leitura. Os mesmos ícones servem de filtro na biblioteca. Use **Minha leitura e anotações** para registrar a página e escrever suas anotações. Esses dados são salvos no dispositivo e incluídos nos backups.
## Backup

Em Configurações há exportação JSON e ZIP e restauração por mesclagem. O ZIP de backup tem limite de 128 MB. O backup ainda deve ser testado no seu aparelho antes de ser usado como única cópia; mantenha a planilha e as fotos originais.



