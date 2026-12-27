// Terraform pipeline for NextGen infrastructure.
// Plan runs on every change; apply needs a manual approval and only runs from main.
pipeline {
  // The agent runs with its own IAM role (no access keys). Each stack then assumes
  // nextgen-terraform (created by /bootstrap): see terraform_role_arn and backend.hcl.
  agent { label 'terraform' }

  options {
    timestamps()
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '30'))
  }

  parameters {
    choice(name: 'STACK', choices: [
      'live/global/me-central-1/ecr',
      'live/nonprod/me-central-1/01-network',
      'live/nonprod/me-central-1/02-eks',
      'live/nonprod/me-central-1/03-platform',
      'live/nonprod/me-central-1/04-data',
      'live/nonprod/me-central-1/05-observability',
      'live/nonprod/eu-south-1/01-network',
      'live/nonprod/eu-south-1/02-eks',
      'live/nonprod/eu-south-1/03-platform',
      'live/nonprod/eu-south-1/04-data',
      'live/nonprod/eu-south-1/05-observability',
    ], description: 'Stack to plan or apply')
    choice(name: 'ACTION', choices: ['plan', 'apply'], description: 'apply asks for approval first')
  }

  environment {
    // Region from the stack path: live/<env>/<region>/<stack>
    AWS_REGION       = "${params.STACK.split('/')[2]}"
    TF_IN_AUTOMATION = 'true'
    TF_INPUT         = '0'
  }

  stages {
    stage('Format') {
      steps { sh 'terraform fmt -check -recursive' }
    }

    // 05-observability zips the incident-assistant Lambda: build it before plan.
    // Needs python3 and pip on the agent.
    stage('Build Lambda') {
      when { expression { params.STACK.endsWith('05-observability') } }
      steps { sh 'modules/incident-assistant/lambda/build.sh' }
    }

    stage('Init') {
      steps {
        dir(params.STACK) { sh 'terraform init -backend-config=../backend.hcl' }
      }
    }

    stage('Validate and lint') {
      steps {
        dir(params.STACK) {
          sh 'terraform validate'
          sh 'tflint --init && tflint --config=$WORKSPACE/.tflint.hcl'
        }
      }
    }

    stage('Plan') {
      steps {
        dir(params.STACK) {
          sh 'terraform plan -out=tfplan -no-color | tee plan.txt'
          archiveArtifacts artifacts: 'plan.txt'
        }
      }
    }

    stage('Approve') {
      when { allOf { expression { params.ACTION == 'apply' }; branch 'main' } }
      steps {
        timeout(time: 30, unit: 'MINUTES') {
          input message: "Apply ${params.STACK}?", submitter: 'devops-leads'
        }
      }
    }

    stage('Apply') {
      when { allOf { expression { params.ACTION == 'apply' }; branch 'main' } }
      steps {
        dir(params.STACK) { sh 'terraform apply -no-color tfplan' }
      }
    }
  }

  post {
    always { cleanWs() }
  }
}
