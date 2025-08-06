#!/bin/bash

# ==============================================================================
# Proxmox LXC Trusted Certificate Manager
# ==============================================================================
# Этот скрипт автоматизирует настройку доверенных SSL-сертификатов
# для LXC-контейнеров путем монтирования общей папки с хоста.
#
# Функции:
# - Интерактивный выбор контейнеров для обработки.
# - Настройка путей монтирования.
# - Опциональная очистка старых сертификатов в контейнерах.
# - Автоматическое добавление bind mount для ненастроенных контейнеров.
# - Автоматическое определение ОС и запуск соответствующей команды обновления.
# ==============================================================================

# --- Цветовые коды для вывода ---
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

# --- ПАРАМЕТРЫ ПО УМОЛЧАНИЮ ---
DEFAULT_HOST_PATH="/usr/local/share/shared-certs"
DEFAULT_TARGET_PATH="/usr/local/share/ca-certificates"

# --- ФУНКЦИИ ---

# Функция обновления сертификатов в зависимости от ОС
update_certs() {
    local vmid=$1
    echo -e "${CYAN}Определение типа ОС и обновление сертификатов для $vmid...${NC}"
    if pct exec $vmid -- test -f /etc/debian_version; then
        echo "Тип ОС: Debian/Ubuntu."
        pct exec $vmid -- update-ca-certificates && echo -e "${GREEN}Успешно.${NC}"
    elif pct exec $vmid -- test -f /etc/redhat-release; then
        echo "Тип ОС: RHEL/CentOS."
        pct exec $vmid -- update-ca-trust && echo -e "${GREEN}Успешно.${NC}"
    elif pct exec $vmid -- test -f /etc/alpine-release; then
        echo "Тип ОС: Alpine Linux."
        pct exec $vmid -- update-ca-certificates && echo -e "${GREEN}Успешно.${NC}"
    else
        echo -e "${YELLOW}Не удалось определить тип ОС для $vmid. Пропустите команду обновления.${NC}"
    fi
}

# --- НАЧАЛО СКРИПТА ---

clear
echo -e "${CYAN}====================================================${NC}"
echo -e "${CYAN} Proxmox LXC Trusted Certificate Manager ${NC}"
echo -e "${CYAN}====================================================${NC}"

# Шаг 1: Настройка путей
echo -e "\n${YELLOW}Шаг 1: Настройка путей монтирования${NC}"
read -p "Путь на хосте Proxmox [По умолч: ${DEFAULT_HOST_PATH}]: " HOST_PATH
HOST_PATH=${HOST_PATH:-$DEFAULT_HOST_PATH}

read -p "Путь монтирования внутри контейнера [По умолч: ${DEFAULT_TARGET_PATH}]: " TARGET_PATH
TARGET_PATH=${TARGET_PATH:-$DEFAULT_TARGET_PATH}

if [ ! -d "$HOST_PATH" ]; then
    echo -e "${RED}Ошибка: Директория на хосте '$HOST_PATH' не существует. Пожалуйста, создайте ее и поместите туда .crt файлы.${NC}"
    exit 1
fi
echo -e "${GREEN}Пути установлены: ${HOST_PATH} -> ${TARGET_PATH}${NC}"


# Шаг 2: Выбор контейнеров
echo -e "\n${YELLOW}Шаг 2: Выбор контейнеров для обработки${NC}"
running_containers=()
while IFS= read -r line; do
    [ -n "$line" ] && running_containers+=("$line")
done < <(pct list | awk 'NR > 1 && $2 == "running" {print $1 " " $3}')

if [ ${#running_containers[@]} -eq 0 ]; then
    echo -e "${RED}Не найдено запущенных LXC контейнеров.${NC}"
    exit 0
fi

i=0
for container_info in "${running_containers[@]}"; do
    vmid=$(echo "$container_info" | awk '{print $1}')
    name=$(echo "$container_info" | awk '{print $2}')
    printf "  [%2d] -> %-5s %s\n" "$i" "$vmid" "$name"
    i=$((i+1))
done

read -p "Введите номера (через пробел), 'all' для всех, или Enter для выхода: " user_choice

[ -z "$user_choice" ] && echo "Отмена." && exit 0

containers_to_process=()
if [[ "$user_choice" == "all" ]]; then
    for container_info in "${running_containers[@]}"; do containers_to_process+=("$(echo "$container_info" | awk '{print $1}')"); done
else
    for index in $user_choice; do
        if [[ "$index" =~ ^[0-9]+$ ]] && [ "$index" -lt "${#running_containers[@]}" ]; then
            containers_to_process+=("$(echo "${running_containers[$index]}" | awk '{print $1}')")
        else
            echo -e "${YELLOW}Предупреждение: неверный номер '$index'. Пропускаем.${NC}"
        fi
    done
fi

[ ${#containers_to_process[@]} -eq 0 ] && echo "${RED}Не выбрано ни одного корректного контейнера.${NC}" && exit 1


# Шаг 3: Опции очистки
echo -e "\n${YELLOW}Шаг 3: Опциональная очистка старых сертификатов в контейнерах${NC}"
echo "Перед обновлением, хотите ли вы удалить старые .pem симлинки?"
echo "  [0] - Нет, не удалять ничего (по умолчанию)."
echo "  [1] - Да, удалить только те, что совпадают с файлами в '$HOST_PATH'."
echo "  [2] - Да, удалить ВСЕ симлинки, указывающие на '$TARGET_PATH'."
read -p "Ваш выбор [0]: " cleanup_choice
cleanup_choice=${cleanup_choice:-0}


# Шаг 4: Обработка
echo -e "\n${CYAN}--- Начало обработки ${#containers_to_process[@]} контейнеров ---${NC}"

for vmid in "${containers_to_process[@]}"; do
  echo -e "\n--- Обработка контейнера $vmid ---"
  NEEDS_RESTART=false

  # Проверяем, настроен ли bind mount
  if ! pct config $vmid | grep -q "mp0: $HOST_PATH,mp=$TARGET_PATH"; then
    echo -e "${YELLOW}Bind mount не настроен или настроен неверно.${NC}"
    read -p "Настроить монтирование mp0 сейчас? (y/N) " -r response
    if [[ "$response" =~ ^[Yy]$ ]]; then
        echo "Конфигурирование точки монтирования mp0..."
        if pct set $vmid --mp0 $HOST_PATH,mp=$TARGET_PATH,ro=1; then
            echo -e "${GREEN}Точка монтирования успешно настроена.${NC}"
            NEEDS_RESTART=true
        else
            echo -e "${RED}Не удалось настроить точку монтирования. Возможно, mp0 уже используется для другой цели. Пропускаем контейнер.${NC}"
            continue
        fi
    else
        echo "Настройка монтирования пропущена. Пропускаем контейнер."
        continue
    fi
  else
    echo "Bind mount уже настроен."
  fi

  # Перезагрузка, если необходимо
  if [ "$NEEDS_RESTART" = true ]; then
      read -p "Контейнер необходимо перезапустить, чтобы применить монтирование. Перезапустить сейчас? (y/N) " -r restart_response
      if [[ "$restart_response" =~ ^[Yy]$ ]]; then
          echo "Остановка контейнера $vmid..."; pct stop $vmid
          echo "Запуск контейнера $vmid..."; pct start $vmid
          echo "Ожидание 5 секунд для полной загрузки..."; sleep 5
      else
          echo "Перезапуск отменен. Обновление сертификатов невозможно. Пропускаем контейнер."
          continue
      fi
  fi

  # Очистка, если выбрана
  case $cleanup_choice in
    1)
      echo "Очистка совпадающих сертификатов..."
      for cert_file in "$HOST_PATH"/*.crt; do
          if [ -f "$cert_file" ]; then
              pem_filename="${cert_file##*/}"
              pem_filename="${pem_filename%.crt}.pem"
              pct exec $vmid -- rm -f "/etc/ssl/certs/$pem_filename"
          fi
      done
      ;;
    2)
      echo "Полная очистка: удаление всех симлинков в целевую папку..."
      pct exec $vmid -- find /etc/ssl/certs -lname "$TARGET_PATH/*" -delete
      ;;
    *)
      echo "Очистка пропущена."
      ;;
  esac

  # Финальное обновление
  update_certs $vmid
done

echo -e "\n${GREEN}--- Обработка всех выбранных контейнеров завершена ---${NC}"
