<?php
declare(strict_types=1);

namespace App\Test\TestCase;

use Cake\TestSuite\TestCase;
use RecursiveDirectoryIterator;
use RecursiveIteratorIterator;

/**
 * Nada pode vir antes do "<?php": é impresso em toda resposta da API.
 *
 * O config/routes.php começava com uma quebra de linha. O navegador ignorava
 * (espaço antes do JSON), mas no app de celular a resposta do
 * `php -S` chegava às vezes com o fim cortado e o JSON não abria.
 */
class ArquivosPhpTest extends TestCase
{
    public function testNenhumArquivoImprimeAlgoAntesDoPhp(): void
    {
        $comProblema = [];
        foreach (['src', 'config'] as $pasta) {
            $arquivos = new RecursiveIteratorIterator(new RecursiveDirectoryIterator(ROOT . DS . $pasta));
            foreach ($arquivos as $arquivo) {
                if ($arquivo->getExtension() !== 'php') {
                    continue;
                }
                $inicio = (string)file_get_contents($arquivo->getPathname(), false, null, 0, 5);
                if ($inicio !== '<?php') {
                    $comProblema[] = substr($arquivo->getPathname(), strlen(ROOT) + 1);
                }
            }
        }

        $this->assertSame([], $comProblema, 'Arquivos com algo antes do "<?php" (ou com BOM)');
    }
}
