#!/bin/bash

echo "Please input your server main ip"
read -p "(such as 8.8.8.8):" main_ip
[[ -z "${main_ip}" ]] && echo "cancel..." && exit 1

echo "Please input how many /24 you want to use, max is 5"
read -p "(such as 1):" user_ip_num
[[ -z "${user_ip_num}" ]] && echo "cancel..." && exit 1

# 开启转发
sysctl -w net.ipv4.ip_forward=1

# 清空 NAT
iptables -t nat -F

# FORWARD 规则
iptables -A FORWARD -i br0 -o eno1 -j ACCEPT
iptables -A FORWARD -i eno1 -o br0 -m state --state RELATED,ESTABLISHED -j ACCEPT

user_ip_head="10.0."

for (( c = 1; c <= ${user_ip_num}; c++ )); do
    for (( d = 1; d <= 255; d++ )); do

        user_ip=${user_ip_head}${c}.${d}

        if (( d < 10 )); then
            ssh_port="6${c}00${d}"
            user_port_first="${c}00${d}0"
            user_port_last="${c}00${d}9"
        elif (( d < 100 )); then
            ssh_port="6${c}0${d}"
            user_port_first="${c}0${d}0"
            user_port_last="${c}0${d}9"
        else
            ssh_port="6${c}${d}"
            user_port_first="${c}${d}0"
            user_port_last="${c}${d}9"
        fi

        # SSH 映射
        iptables -t nat -A PREROUTING -p tcp --dport ${ssh_port} -j DNAT --to-destination ${user_ip}:22

        # 端口段映射
        iptables -t nat -A PREROUTING -p tcp --dport ${user_port_first}:${user_port_last} -j DNAT --to-destination ${user_ip}
        iptables -t nat -A PREROUTING -p udp --dport ${user_port_first}:${user_port_last} -j DNAT --to-destination ${user_ip}

    done

    iptables -t nat -A POSTROUTING -s 10.0.${c}.0/24 -o eno1 -j SNAT --to-source ${main_ip}

done

# 保存规则（Debian 12）
apt install -y iptables-persistent
netfilter-persistent save

echo "Done"
