/* Copyright (c) 2018-2019, NVIDIA CORPORATION. All rights reserved.
 *
 * Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions
 * are met:
 *  * Redistributions of source code must retain the above copyright
 *    notice, this list of conditions and the following disclaimer.
 *  * Redistributions in binary form must reproduce the above copyright
 *    notice, this list of conditions and the following disclaimer in the
 *    documentation and/or other materials provided with the distribution.
 *  * Neither the name of NVIDIA CORPORATION nor the names of its
 *    contributors may be used to endorse or promote products derived
 *    from this software without specific prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS ``AS IS'' AND ANY
 * EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
 * IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
 * PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE COPYRIGHT OWNER OR
 * CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
 * EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
 * PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
 * PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY
 * OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 * (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
 * OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

#include "Common.hlsl"

// ------------------------------------------------------------
// Closest hit: считаем цвет попадани€ луча в треугольник.
// “ут же делаем несколько "режимов визуализации" дл€ защиты.
// ------------------------------------------------------------

[shader("closesthit")]
void ClosestHit(inout HitInfo payload, Attributes attrib)
{
    // 1) индекс треугольника и барицентрики
    uint triangleIndex = PrimitiveIndex();
    float3 barycentrics = float3(
        1.0f - attrib.uv.x - attrib.uv.y,
        attrib.uv.x,
        attrib.uv.y
    );

    // 2) вытаскиваем позицию и UV вершины
    VertexAttributes vertex = GetVertexAttributes(triangleIndex, barycentrics);

    // 3) базовый цвет из текстуры по UV
    // textureResolution.x = ширина текстуры (задаЄтс€ с CPU)
    int2 texCoord = (int2) floor(vertex.uv * textureResolution.x);
    float3 baseColor = albedo.Load(int3(texCoord, 0)).rgb;

    // --------------------------------------------------------
    // " расивый" базовый режим: текстура + UV-градиент + сетка + туман
    // --------------------------------------------------------

    // градиент по UV (дл€ нагл€дности интерпол€ции)
    float3 uvColor = float3(vertex.uv, 0.0f); // R = U, G = V

    // решЄтка по UV (сетка 10x10)
    float2 uvScaled = vertex.uv * 10.0f;
    float2 uvCell = frac(uvScaled);
    float2 gridLines = step(0.9f, uvCell); // тонкие полоски в конце €чейки
    float gridMask = max(gridLines.x, gridLines.y);
    float3 gridColor = lerp(float3(0.0f, 0.0f, 0.0f),
                            float3(1.0f, 1.0f, 1.0f),
                            gridMask);

    // рассто€ние до хита (по лучу)
    float dist = RayTCurrent();

    // простой "туман" по рассто€нию
    float fogFactor = saturate(dist / 25.0f);
    float3 fogColor = float3(0.6f, 0.6f, 0.7f);

    // смешиваем: текстура + немного UV-градиента
    float3 texUvMix = lerp(baseColor, uvColor, 0.4f);
    // поверх добавл€ем сетку как оверлей
    float3 withGrid = lerp(texUvMix, gridColor, 0.3f * gridMask);
    // и подмешиваем туман
    float3 finalColor = lerp(withGrid, fogColor, fogFactor);

    // --------------------------------------------------------
    // ƒополнительные debug-картинки
    // --------------------------------------------------------

    // глубина сло€ми (полоски Ч видно, как лучи "углубл€ютс€" в сцену)
    float depthNorm = saturate(dist / 25.0f);
    float stripes = floor(depthNorm * 20.0f) / 20.0f;
    float3 depthColor = lerp(float3(1.0f, 0.0f, 0.0f),
                             float3(0.0f, 0.0f, 1.0f),
                             stripes);

    // направление луча (world space), по модулю Ч дл€ красоты
    float3 rayDir = normalize(WorldRayDirection());
    float3 rayDirColor = abs(rayDir);

    // --------------------------------------------------------
    // ¬ыбор режима отображени€.
    // CPU записывает режим в MaterialCB.textureResolution.y
    // (мы еЄ называем debugMode).
    // --------------------------------------------------------

    int debugMode = (int) textureResolution.y;

    float3 outColor = finalColor; // режим 0 Ч обычна€ картинка

    if (debugMode == 1)
    {
        // режим 1: чистые UV (проверка развертки)
        outColor = uvColor;
    }
    else if (debugMode == 2)
    {
        // режим 2: глубина сло€ми (RayTCurrent визуализирован)
        outColor = depthColor;
    }
    else if (debugMode == 3)
    {
        // режим 3: направление луча (WorldRayDirection)
        outColor = rayDirColor;
    }

    // в payload пишем выбранный цвет и дистанцию
    payload.ShadedColorAndHitT = float4(outColor, dist);
}
