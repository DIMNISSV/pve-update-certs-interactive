# pve-update-certs-interactive
Script for auto updating your root certs from pve host to all LXC.

# Get Started

## Download

Using curl:
```
curl https://raw.githubusercontent.com/DIMNISSV/pve-update-certs-interactive/refs/heads/master/update_certs_interactive.sh -o update_certs_interactive.sh
```

or using wget:
```
wget https://raw.githubusercontent.com/DIMNISSV/pve-update-certs-interactive/refs/heads/master/update_certs_interactive.sh
```

or using git:
```
git clone https://github.com/DIMNISSV/pve-update-certs-interactive.git && cd pve-update-certs-interactive
```

## Make executable

```
chmod +x update_certs_interactive.sh
```

## Run

```
./update_certs_interactive.sh
```

## Result

```
====================================================
 Proxmox LXC Trusted Certificate Manager 
====================================================

Шаг 1: Настройка путей монтирования
Путь на хосте Proxmox [По умолч: /usr/local/share/shared-certs]: 
Путь монтирования внутри контейнера [По умолч: /usr/local/share/ca-certificates]: 
Пути установлены: /usr/local/share/shared-certs -> /usr/local/share/ca-certificates

Шаг 2: Выбор контейнеров для обработки
  [ 0] -> 100   my-sever-0
  [ 1] -> 101   my-sever-1
Введите номера (через пробел), 'all' для всех, или Enter для выхода: 1

Шаг 3: Опциональная очистка старых сертификатов в контейнерах
Перед обновлением, хотите ли вы удалить старые .pem симлинки?
  [0] - Нет, не удалять ничего (по умолчанию).
  [1] - Да, удалить только те, что совпадают с файлами в '/usr/local/share/shared-certs'.
  [2] - Да, удалить ВСЕ симлинки, указывающие на '/usr/local/share/ca-certificates'.
Ваш выбор [0]: 1

--- Начало обработки 1 контейнеров ---

--- Обработка контейнера 101 ---
Bind mount не настроен или настроен неверно.
Настроить монтирование mp0 сейчас? (y/N) y
Конфигурирование точки монтирования mp0...
Точка монтирования успешно настроена.
Контейнер необходимо перезапустить, чтобы применить монтирование. Перезапустить сейчас? (y/N) y
Остановка контейнера 101...
Запуск контейнера 101...
Ожидание 5 секунд для полной загрузки...
Очистка совпадающих сертификатов...
Определение типа ОС и обновление сертификатов для 101...
Тип ОС: Debian/Ubuntu.
Updating certificates in /etc/ssl/certs...
rehash: warning: skipping ca-certificates.crt,it does not contain exactly one certificate or CRL
1 added, 0 removed; done.
Running hooks in /etc/ca-certificates/update.d...
done.
Успешно.

--- Обработка всех выбранных контейнеров завершена ---
```

# Language / contributing

Yes, now script is in Rissian, but slightly later I'll translate it.

You can help me with it by contibuting.

just fork, clone, edit and create pull request: I'll merge those.

# License 

The script is MIT licensed. You can do anything what you want.
