<?php
declare(strict_types=1);

namespace App\Controller\Api\V1;

use App\Controller\Api\ApiController;
use Cake\Http\Response;

class MaritalStatusesController extends ApiController
{
    // GET /api/v1/marital-statuses (público). Os apagados ("Namorando" e
    // "Separado", desde 2026-12-03) não aparecem.
    public function index(): Response
    {
        $this->request->allowMethod(['get']);

        $statuses = $this->fetchTable('MaritalStatuses')->find()
            ->where(['deleted IS' => null])
            ->orderBy(['id' => 'ASC'])
            ->all()
            ->map(fn($s) => ['id' => $s->id, 'title' => $s->title])
            ->toArray();

        return $this->apiResponse(['data' => array_values($statuses)]);
    }
}
