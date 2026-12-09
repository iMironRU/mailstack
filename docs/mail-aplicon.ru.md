# Почта aplicon.ru (09.12.2026)

Домен переведён на собственный сервер poste.io. До этого почты не было вообще: ни MX,
ни SPF, ни DKIM, ни DMARC — адрес `hello@aplicon.ru` в бланке и на сайте не работал.

## Что заведено

| Ящик | Зачем | Пароль |
|---|---|---|
| `hello@aplicon.ru` | основной рабочий адрес | Vault `services/poste-aplicon` → `hello_password` |
| `noreply@aplicon.ru` | только отправка счетов и документов | Vault `services/poste-aplicon` → `noreply_password` |
| `dmarc@aplicon.ru` | приём отчётов DMARC | Vault `services/poste-aplicon` → `dmarc_password` |

Сервер: poste.io на VPS `135.106.219.145` (hostname `mail.send2me.ru`), вебморда
`https://mail.send2me.ru`.

## DNS (зона aplicon.ru, Selectel)

| Тип | Имя | Значение |
|---|---|---|
| MX | `@` | `10 mail.send2me.ru.` |
| TXT | `@` | `v=spf1 mx include:spf.send2me.ru ~all` |
| TXT | `s20261209443._domainkey` | `v=DKIM1; k=rsa; p=…` (ключ 2048) |
| TXT | `_dmarc` | `v=DMARC1; p=none; rua=mailto:dmarc@aplicon.ru; fo=1` |
| CNAME | `mail` | `mail.send2me.ru.` |

Было: записей почты не было (только A на GitHub Pages, `cp`, `upd`, `www`, `academ`, `framework`).

Откат: удалить MX/TXT/CNAME выше. Всё остальное — веб-записи — не трогается.

## Исходящая почта

- Маршрут poste → релей: `smtp_routes = "*:mail.labpechatey.ru;587"` (Exim на `82.148.245.97`,
  он же `cp.aplicon.ru`).
- SPF-доверие через `include:spf.send2me.ru` → `v=spf1 ip4:82.148.245.97 ~all`.
- Домен добавлен в allowlist релея: `/etc/exim4/relay-sender-domains` на `82.148.245.97`.
- Проверка Port25: SPF pass, DKIM pass (`d=aplicon.ru`), iprev pass.
- First letter to Yandex landed in Spam (`X-Yandex-Spam: 1`) при spf/dkim pass — нулевая
  репутация домена. Лечится: «Не спам» в ящике получателя, регистрация домена в
  postmaster.yandex.ru, живая переписка; через неделю-две — DMARC `p=quarantine`.

## Автоответ на noreply@

Sieve-скрипт ящика `/data/domains/aplicon.ru/noreply/sieve/Default.sieve`:

- `redirect :copy "hello@aplicon.ru"` — копия каждого входящего владельцу;
- `vacation :days 2 :mime …` — HTML-отбивка с текстовой альтернативой, один ответ
  адресату раз в два дня.

Грабли: `editheader` в личном скрипте запрещён (падает в рантайме, ошибка только в
`.dovecot.sieve.log`); проверять синтаксис `sievec` надо путём внутри контейнера.

## Настройки для 1С (и любого клиента)

| Параметр | Значение |
|---|---|
| Адрес электронной почты | `noreply@aplicon.ru` |
| Имя отправителя | `ООО «Апликон»` |
| Сервер исходящей (SMTP) | `mail.send2me.ru`, порт `465`, SSL/TLS |
| (альтернатива) | `mail.send2me.ru`, порт `587`, STARTTLS |
| Пользователь | `noreply@aplicon.ru` (полный адрес, не просто `noreply`) |
| Пароль | Vault `services/poste-aplicon` → `noreply_password` |
| Аутентификация | обязательна, PLAIN/LOGIN |
| Сервер входящей (IMAP), если нужен | `mail.send2me.ru`, порт `993`, SSL/TLS |
| Порт 143 | закрыт, не использовать |

**Важно:** poste не разрешает отправку от чужого имени — при попытке подставить другой
адрес в «От» сервер отвечает `550 You are not allowed to send emails as <адрес> while
logged as noreply@aplicon.ru`. В 1С адрес отправителя должен быть ровно `noreply@aplicon.ru`;
для ответов контрагентов указывайте `hello@aplicon.ru` в подписи письма, а не в поле «От».

## Проверки, которые уже прошли

- RCPT-проба снаружи: `hello@`/`dmarc@` → 250, выдуманный адрес → 550 (не catch-all).
- Письмо `hello@` → `imiron.ru@ya.ru`: доставлено в `mx.yandex.ru`, SPF и DKIM pass.
- Письмо на `noreply@`: копия пришла в `hello@`, автоответ ушёл отправителю,
  повторное письмо второго ответа не вызвало.
- Вход по IMAP и AUTH на 465/587 всеми тремя ящиками.

## Что осталось

- Зарегистрировать домен в postmaster.yandex.ru (нужен аккаунт владельца).
- Через 1–2 недели поднять DMARC до `p=quarantine`.
- Бэкап `/data` poste (ящики, DKIM-ключи) — решение владельца по резервированию.
