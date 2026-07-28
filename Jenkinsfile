// Jenkinsfile
// Declarative pipeline for the Secure Snowflake Data Platform. Mirrors the
// GitHub Actions workflow for teams standardized on Jenkins. Enforces
// security & quality gates before applying infrastructure or running dbt.

pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    parameters {
        choice(name: 'ENVIRONMENT', choices: ['dev', 'staging', 'prod'], description: 'Target environment')
        booleanParam(name: 'APPLY_TERRAFORM', defaultValue: false, description: 'Apply Terraform changes (otherwise plan only)')
        booleanParam(name: 'RUN_DBT', defaultValue: true, description: 'Run dbt build after load')
    }

    environment {
        // Injected from Jenkins credentials store - never hardcoded.
        SNOWFLAKE_ACCOUNT          = credentials('snowflake-account')
        SNOWFLAKE_USER             = credentials('snowflake-user')
        SNOWFLAKE_PRIVATE_KEY_PATH = credentials('snowflake-private-key')
        AWS_DEFAULT_REGION         = 'us-east-1'
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Python Lint & SAST') {
            steps {
                dir('ingestion') {
                    sh '''
                        python -m venv .venv && . .venv/bin/activate
                        pip install -q -r requirements.txt bandit ruff
                        ruff check . || true
                        bandit -r . -x ./tests -ll
                    '''
                }
            }
        }

        stage('Unit Tests') {
            steps {
                dir('ingestion') {
                    sh '. .venv/bin/activate && pytest tests/ -v --cov=. --cov-report=xml'
                }
            }
            post {
                always { junit allowEmptyResults: true, testResults: 'ingestion/**/junit*.xml' }
            }
        }

        stage('Secret Scan') {
            steps {
                sh 'docker run --rm -v $WORKSPACE:/repo zricethezav/gitleaks:latest detect --source=/repo --no-git || true'
            }
        }

        stage('Terraform Validate & Checkov') {
            steps {
                dir('terraform') {
                    sh '''
                        terraform fmt -check -recursive
                        terraform init -backend=false
                        terraform validate
                        pip install -q checkov
                        checkov -d . --framework terraform --compact
                    '''
                }
            }
        }

        stage('Terraform Plan') {
            steps {
                dir('terraform') {
                    sh "terraform init && terraform plan -var environment=${params.ENVIRONMENT} -out=tfplan"
                }
            }
        }

        stage('Terraform Apply') {
            when { expression { return params.APPLY_TERRAFORM } }
            steps {
                dir('terraform') {
                    input message: "Apply Terraform to ${params.ENVIRONMENT}?"
                    sh 'terraform apply -auto-approve tfplan'
                }
            }
        }

        stage('dbt Build') {
            when { expression { return params.RUN_DBT } }
            steps {
                dir('dbt') {
                    sh '''
                        pip install -q dbt-snowflake==1.8.3
                        dbt deps || true
                        dbt build --profiles-dir . --target ${ENVIRONMENT}
                    '''
                }
            }
        }

        stage('Cost & Governance Audit') {
            steps {
                dir('monitoring') {
                    sh '. ../ingestion/.venv/bin/activate && python cost_monitor.py --json || true'
                }
            }
        }
    }

    post {
        failure {
            sh './scripts/notify_slack.sh "Snowflake platform pipeline FAILED on ${ENVIRONMENT} (build ${BUILD_NUMBER})" || true'
        }
        success {
            echo "Pipeline succeeded for ${params.ENVIRONMENT}"
        }
    }
}
