# fangui

Curva de ventoinha pré-definida para Macs Apple Silicon (M1–M5), direto no terminal,
no estilo do `mactop`. A lógica de SMC e o visual vêm do
[CurveFan](https://github.com/BeastOrange/CurveFan), portados para Crystal.

```
  fangui  Apple M4 · 1 fan · 1000–4900 RPM                                           CURVE 20%
╭─ Fan ────────────────────────╮╭─ Temperatures ───────────────╮╭─ Control ────────────────────╮
│ 1656 RPM                     ││ CPU      56.3°C  max 58°     ││ State   fangui curve         │
│ ▕████░░░░░░░░░░░░░░░░░░▏ 17% ││ GPU      50.8°C              ││ Now     60°C → 20%           │
│ range 1000–4900              ││ Memory   44.8°C              ││ Target  1780 RPM             │
│ mode  manual                 ││ Curve    56.3°C  smoothed    ││ Editing 50°C → Auto          │
╰──────────────────────────────╯╰──────────────────────────────╯╰──────────────────────────────╯
                                      56.3°C
     ╭─ Fan curve ───────────────────────▼─────────────────────────────────────────────────────╮
     │                                   ┊                                                     │
     │                                   ┊                                                     │
     │                                   ┊                                                     │
100% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━●━━━━━━━━━●━━━━━│
 90% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 80% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━●━━━━━┛┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 70% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 60% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━●━━━━━┛┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 50% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 40% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┏━━━●━━━━━┛┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 30% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┊┈┈┈┃┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 20% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┏━━━●━━━━━┛┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
 10% ┤┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈Auto┈┈┈┃┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
Auto ┤━━━━○━━━━━━━━○━━━━━━━━━◉━━━━━┛┈┈┈┈┈┊┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│
     │                                   ┊                                                     │
     │                                   ┊                                                     │
     │                                   ┊                                                     │
     ╰────┬────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────────┬─────╯
        <30°C     40°C      50°C      60°C      70°C      80°C      90°C     100°C     100°C<

 ←/→ temperature   ↑/↓ power   / command   q quit
```

## Como funciona

- **Eixo X — temperatura:** `<30°C`, `40°C`, `50°C`, … `100°C`, `100°C<`. A coluna
  `N°C` vale para temperaturas entre `N-10` e `N` (ex.: `40°C` = 30–40°C).
- **Eixo Y — potência:** `Auto`, `10%`, `20%` … `100%`.
  - `Auto` = o macOS controla a ventoinha naquela faixa (fangui não mexe em nada).
  - `10–100%` = fração da faixa de RPM da ventoinha (0% = mínimo, 100% = máximo;
    num M4 com 1000–4900 RPM, 30% = 2170 RPM).
- **Temperatura da curva:** a mais quente entre a média da CPU e a média da GPU,
  suavizada (no máximo 3°C/s, como no CurveFan). Para descer de coluna, a temperatura
  precisa cair 2°C abaixo do limite (histerese), para a ventoinha não ficar oscilando.
- **RPM:** muda no máximo 600 RPM/s em direção ao alvo (como no CurveFan).

Os sensores são descobertos lendo todas as chaves do SMC (`Tp*`/`Te*` = CPU,
`Tg*` = GPU, `Tm*` = memória), então funciona do M1 ao M5 sem tabela por chip.

## Instalação

Requisitos: Mac Apple Silicon e [Crystal](https://crystal-lang.org) ≥ 1.22.3
(`brew install crystal`).

```sh
make install          # compila em release e instala em ~/.local/bin/fangui
make install PREFIX=/usr/local   # (com sudo) para instalar em /usr/local/bin
```

## Uso

```sh
sudo fangui       # controla a ventoinha (escrever no SMC exige root)
fangui            # só monitora: edita a curva e mostra o que faria
fangui --demo     # hardware simulado — nada é lido nem escrito no SMC
```

### Teclas

| Ação                        | Normal          | Modo vim               |
| --------------------------- | --------------- | ---------------------- |
| Temperatura anterior/próxima | `←` / `→`       | `h` / `l` (e setas)    |
| Mais / menos potência        | `↑` / `↓`       | `k` / `j` (e setas)    |
| Primeira / última coluna     | `Home` / `End`  | `0` / `$`              |
| Linha de comando             | `/`             | `/` ou `:`             |
| Ajuda                        | `?`             | `?`                    |
| Sair                         | `q`, `Ctrl+C`   | `q`, `:q`              |

### Comandos

| Comando  | O que faz                                                           |
| -------- | ------------------------------------------------------------------- |
| `/vim`   | liga/desliga o modo vim — mostra `vim mode (activated)` / `(deactivated)` e fica salvo |
| `/reset` | volta a curva padrão                                                |
| `/help`  | mostra a ajuda                                                      |
| `/quit`  | sai (`/q`, `:q`, `:wq` também)                                      |

Cada alteração da curva é salva na hora em `~/.config/fangui/config.json`
(com `sudo`, continua sendo o arquivo do seu usuário):

```json
{
  "vim_mode": true,
  "curve": [null, null, null, 20, 40, 60, 80, 100, 100]
}
```

`null` = Auto; os números são a potência em % para `<30°C` … `100°C<`.

## Segurança

Controle manual de ventoinha tem risco térmico. O fangui devolve a ventoinha ao
macOS (modo automático) sempre que:

- você sai (`q`, `Ctrl+C`, `/quit`), o terminal é fechado (`SIGHUP`) ou o processo
  recebe `SIGTERM`/`SIGINT`;
- a coluna atual está em `Auto`;
- a temperatura passa de **105°C** (thermal guard);
- os sensores não respondem ou o SMC dá erro.

A curva só é aplicada **enquanto o fangui está aberto**. Se o processo for morto
com `kill -9`, a ventoinha fica no último valor até o Mac dormir/reiniciar —
abra e feche o fangui (`sudo fangui`, depois `q`) para devolvê-la ao macOS.

## Desenvolvimento

```sh
make setup    # shards install + compila bin/ameba + ativa o hook de pre-commit
make check    # ameba + crystal spec
make demo     # roda com hardware simulado
```

O hook `.githooks/pre-commit` roda o [Ameba](https://github.com/crystal-ameba/ameba)
(config em `.ameba.yml`) e os specs antes de cada commit; o commit é bloqueado se
algum falhar.

Estrutura:

```
src/fangui.cr               entrada do comando `fangui`
src/fan_gui/smc/            acesso ao AppleSMC via IOKit + simulador (--demo/specs)
src/fan_gui/hardware.cr     ventoinhas, sensores, unlock/restore do modo manual
src/fan_gui/curve.cr        curva em degraus (colunas de temperatura × níveis)
src/fan_gui/controller.cr   aplica a curva a cada segundo, devolve ao macOS
src/fan_gui/config.cr       ~/.config/fangui/config.json
src/fan_gui/tui/            terminal raw, teclas, canvas, cores
src/fan_gui/ui/             tela, gráfico, app (teclas/comandos), loop
```

## Créditos

Acesso ao SMC, decodificação, sequência de unlock/restore, limites de variação e
estética portados do [CurveFan](https://github.com/BeastOrange/CurveFan) (MIT) —
veja `THIRD_PARTY_NOTICES.md`.

## Licença

MIT — Matheus Basso.
