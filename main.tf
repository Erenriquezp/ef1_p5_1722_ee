provider "aws" {
    region = "us-east-1"  
}

resource "aws_security_group" "elb_sg" {
    name = "elb-sg"
    vpc_id = "vpc-0a144b21b34dcee32"  
}

resource "aws_security_group" "ec2_sg" {
    name = "ec2-sg"
    vpc_id = "vpc-0a144b21b34dcee32"  
}


resource "aws_vpc_security_group_ingress_rule" "elb_http" {
    security_group_id = aws_security_group.elb_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"  
}

resource "aws_vpc_security_group_egress_rule" "elb_ec2" {
    security_group_id = aws_security_group.elb_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.ec2_sg.id  
}

resource "aws_vpc_security_group_ingress_rule" "ec2_http" {
    security_group_id = aws_security_group.ec2_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.elb_sg.id  
}

resource "aws_vpc_security_group_egress_rule" "ec2_all" {
    security_group_id = aws_security_group.ec2_sg.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"  
}

resource "aws_instance" "instancias" {
    count = 3
    ami = "ami-0f9601fd6d013c5fe"
    instance_type = "t3.medium"
    subnet_id = ["subnet-01b835fdf86fa0b0d", "subnet-0bf3dd32beb63d589", "subnet-0efbd37e14eae4a12"][count.index]
    vpc_security_group_ids = [ aws_security_group.ec2_sg.id ]
    user_data = <<-EOT
        #!/bin/bash
        dnf install -y httpd git
        git clone https://github.com/edison-89/app-web-cloud.git
        sudo cp -r app-web-cloud/. /var/www/html/
        echo "OK" >/var/www/html/health.html
        sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html
        systemctl enable --now httpd
    EOT

    tags = {
      Name = "web-${count.index + 1}"
    }
}

resource "aws_lb" "alb" {
    name = "alb-web"
    load_balancer_type = "application"
    security_groups = [ aws_security_group.elb_sg.id ]
    subnets = ["subnet-01b835fdf86fa0b0d", "subnet-0bf3dd32beb63d589", "subnet-0efbd37e14eae4a12"]  
}

resource "aws_lb_target_group" "tg" {
    name = "tg-web"
    port = 80
    protocol = "HTTP"
    vpc_id = "vpc-0a144b21b34dcee32"

    health_check {
      path = "/health.html"
    }
}

resource "aws_lb_target_group_attachment" "registro" {
    count = 3
    target_group_arn = aws_lb_target_group.tg.arn
    target_id = aws_instance.instancias[count.index].id
    port = 80  
}

resource "aws_lb_listener" "listener" {
    load_balancer_arn = aws_lb.alb.arn
    port = 80
    protocol = "HTTP"

    default_action {
      type = "forward"
      target_group_arn = aws_lb_target_group.tg.arn
    }  
}
