// Pipeline CD: Checkout -> Build & Push -> Terraform Apply -> Wait & Deploy -> Smoke Test
// post: terraform destroy, chyba DESTROY_ON_FAILURE=false lub KEEP_ON_SUCCESS=true - wtedy EC2 zostaje do auto-shutdown po 30 min
//
// Wymagane w Jenkinsie:
//   Credentials:  aws-jenkins-ci (Access Key ID / Secret)
//                 ghcr-pat       (GitHub user / PAT write:packages)
//                 ec2-ssh-key    (SSH Username with private key: ec2-user)
//   Zmienna globalna: TF_STATE_BUCKET (nazwa bucketu S3 na stan Terraforma)

pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    timeout(time: 20, unit: 'MINUTES')
    timestamps()
    skipDefaultCheckout()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  triggers {
    pollSCM('H/2 * * * *') // co 2 min sprawdza czy main się zmienił
  }

  // przyciski(opcje) w UI
  parameters {
    booleanParam(
      name: 'DESTROY_ON_FAILURE',
      defaultValue: true,
      description: 'Odznacz przy recznym uruchomieniu, aby po NIEUDANYM buildzie zostawic EC2 do debugowania.'
    )
    booleanParam(
      name: 'KEEP_ON_SUCCESS',
      defaultValue: false,
      description: 'Zaznacz przy recznym uruchomieniu, aby po UDANYM smoke tescie zostawic dzialajaca EC2 (np. do pokazania). Maszyna i tak wylaczy sie sama 30 min po starcie.'
    )
  }

  environment {
    IMAGE_REPO         = 'ghcr.io/kubapadlo/aws-deploy'
    AWS_DEFAULT_REGION = 'eu-central-1'
    TF_IN_AUTOMATION   = 'true' // terraform działa sam, nie czekając na input usera
    TF_INPUT           = '0'
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
        script {
          env.SHORT_SHA = sh(script: 'git rev-parse --short=7 HEAD', returnStdout: true).trim() // pobranie SHA ostatniego commita
          env.IMAGE     = "${env.IMAGE_REPO}:${env.SHORT_SHA}"
        }
        sh 'test -n "$TF_STATE_BUCKET" || { echo "Brak globalnej zmiennej TF_STATE_BUCKET"; exit 1; }'
        echo "Commit ${env.SHORT_SHA} -> obraz ${env.IMAGE}"
      }
    }

    stage('Docker Build & Push') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'ghcr-pat',
            usernameVariable: 'GHCR_USER', passwordVariable: 'GHCR_TOKEN')]) {
          sh '''
            trap 'docker logout ghcr.io >/dev/null 2>&1 || true' EXIT  
            echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USER" --password-stdin
            docker build --build-arg APP_VERSION="$SHORT_SHA" -t "$IMAGE" app
            # kilka prob w przypadku timeoutu
            for i in 1 2 3; do docker push "$IMAGE" && break; [ "$i" -eq 3 ] && exit 1; sleep 10; done
            docker image rm "$IMAGE" || true
          '''
        }
        // trap gwarantuje wylogowanie na koniec pracy

      }
    }

    stage('Terraform Apply') {
      steps {
        script {
          writeTfvars()           // tworzy i uzupełnia plik .tfvars (.env)
          withAwsCredentials {    // "z użycie kluczy z Jenkins Credentials"
            dir('infra') {
              sh '''
                terraform init -backend-config="bucket=$TF_STATE_BUCKET"
                terraform apply -auto-approve -var-file=jenkins.tfvars
              '''
              env.EC2_IP = sh(script: 'terraform output -raw public_ip', returnStdout: true).trim()
            }
          }
        }
        echo "EC2: ${env.EC2_IP}"
      }
    }

    stage('Wait for EC2 & Deploy') {
      steps {
        withCredentials([sshUserPrivateKey(credentialsId: 'ec2-ssh-key',
            keyFileVariable: 'SSH_KEY', usernameVariable: 'SSH_USER')]) {
          sh '''
            ssh_ec2() {
              ssh -i "$SSH_KEY" -o BatchMode=yes -o ConnectTimeout=5 \
                  -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
                  "$SSH_USER@$EC2_IP" "$@"
            }

            echo "Czekam na SSH (max 5 min)..."
            for i in $(seq 1 30); do
              ssh_ec2 true && break
              [ "$i" -eq 30 ] && { echo "SSH niedostepne po 5 minutach"; exit 1; }
              sleep 10
            done

            echo "Czekam na zakonczenie user_data (cloud-init)..."
            # 0 = done, 2 = done z ostrzezeniami (nowsze cloud-init); 1 = blad
            rc=0; ssh_ec2 'cloud-init status --wait > /dev/null' || rc=$?
            [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || { ssh_ec2 'cloud-init status --long'; exit 1; }

            ssh_ec2 "sudo docker rm -f app || true; \
                     sudo docker run -d --name app --restart unless-stopped -p 80:3000 -e PORT=3000 $IMAGE"
          '''
        }
      }
    }

    stage('Smoke Test') {
      steps {
        sh '''
          curl -fsS --retry 10 --retry-delay 5 --retry-all-errors "http://$EC2_IP/health" -o health.json
          cat health.json; echo
          jq -e '.status == "ok"' health.json

          curl -fsS "http://$EC2_IP/" -o root.json
          cat root.json; echo
          jq -e --arg v "$SHORT_SHA" '.version == $v' root.json
        '''
      }
    }
  }

  post {
    // "always" obejmuje tez ABORTED i TIMEOUT buildy.
    always {
      script {
        String result = currentBuild.currentResult
        boolean keepForDebug = result == 'FAILURE' && params.DESTROY_ON_FAILURE == false
        boolean keepOnSuccess = result == 'SUCCESS' && params.KEEP_ON_SUCCESS == true
        if (keepForDebug || keepOnSuccess) {
          String reason = keepForDebug ? 'DESTROY_ON_FAILURE=false' : 'KEEP_ON_SUCCESS=true'
          echo "${reason} -> infrastruktura ZOSTAJE: http://${env.EC2_IP ?: 'n/d'}/ . " +
               'Wylacz job (Disable Project), aby Poll SCM jej nie zniszczyl. ' +
               'Maszyna sama sie usunie 30 min po starcie; SG i key pair posprzata kolejny build.'
        } else {
          terraformDestroy()
        }
      }
    }
    cleanup {
      cleanWs()
    }
  }
}

// tworzy i uzupełnia plik .tfvars (.env)
// pobiera IP hosta jenkinsa i klucz publiczny ssh
def writeTfvars() {
  withCredentials([sshUserPrivateKey(credentialsId: 'ec2-ssh-key', keyFileVariable: 'SSH_KEY')]) {
    sh '''
      [ -f infra/jenkins.tfvars ] && exit 0
      ip="$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')"
      pub="$(ssh-keygen -y -f "$SSH_KEY")"
      printf 'allowed_cidr   = "%s/32"\\nssh_public_key = "%s"\\n' "$ip" "$pub" > infra/jenkins.tfvars
      echo "allowed_cidr = $ip/32"
    '''
  }
}

def withAwsCredentials(Closure body) {
  withCredentials([usernamePassword(credentialsId: 'aws-jenkins-ci',
      usernameVariable: 'AWS_ACCESS_KEY_ID', passwordVariable: 'AWS_SECRET_ACCESS_KEY')]) {
    body()
  }
}

def terraformDestroy() {
  if (!fileExists('infra/main.tf') || !env.TF_STATE_BUCKET) {
    echo 'Brak checkoutu lub TF_STATE_BUCKET - pomijam terraform destroy (bezpiecznik: shutdown po 30 min).'
    return
  }
  writeTfvars()
  withAwsCredentials {
    dir('infra') {
      sh '''
        terraform init -backend-config="bucket=$TF_STATE_BUCKET"
        terraform destroy -auto-approve -var-file=jenkins.tfvars
      '''
    }
  }
}
