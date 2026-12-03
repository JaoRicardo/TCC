<?php
declare(strict_types=1);

namespace App\Controller\Api\V1;

use App\Controller\Api\ApiController;
use App\Service\AvisoPrivacidade;
use Cake\Http\Response;

class PrivacidadeController extends ApiController
{
    // GET /api/v1/privacidade (público): o Aviso de Privacidade, para o site e o app.
    public function index(): Response
    {
        $this->request->allowMethod(['get']);

        return $this->apiResponse(['data' => AvisoPrivacidade::paraApi()]);
    }
}
