# log group where the backend application logs are stored in CloudWatch
resource "aws_cloudwatch_log_group" "backend" {
  name              = "/task-manager/${var.environment}/backend"  # log group path includes environment to separate dev and prod logs
  retention_in_days = 7                                           # automatically delete logs older than 7 days to control storage costs
}

# alarm that fires when the RDS database CPU usage is too high
resource "aws_cloudwatch_metric_alarm" "rds_cpu" {
  alarm_name          = "task-manager-${var.environment}-rds-cpu"  # alarm name includes environment
  comparison_operator = "GreaterThanThreshold"                     # trigger when the metric goes above the threshold
  evaluation_periods  = 2                                          # must breach the threshold for 2 consecutive periods before alarming
  metric_name         = "CPUUtilization"                           # the metric we are watching
  namespace           = "AWS/RDS"                                  # the AWS service namespace for RDS metrics
  period              = 120                                        # check the metric every 120 seconds (2 minutes)
  statistic           = "Average"                                  # use the average CPU across the period
  threshold           = 80                                         # alarm if CPU goes above 80%

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.identifier  # target this specific RDS instance
  }

  alarm_description = "RDS CPU above 80%"  # human-readable description shown in the AWS console
}

# alarm that fires when the Redis cache CPU usage is too high
resource "aws_cloudwatch_metric_alarm" "redis_cpu" {
  alarm_name          = "task-manager-${var.environment}-redis-cpu"  # alarm name includes environment
  comparison_operator = "GreaterThanThreshold"                       # trigger when the metric goes above the threshold
  evaluation_periods  = 2                                            # must breach the threshold for 2 consecutive periods before alarming
  metric_name         = "CPUUtilization"                             # the metric we are watching
  namespace           = "AWS/ElastiCache"                            # the AWS service namespace for ElastiCache metrics
  period              = 120                                          # check the metric every 120 seconds (2 minutes)
  statistic           = "Average"                                    # use the average CPU across the period
  threshold           = 80                                           # alarm if CPU goes above 80%

  dimensions = {
    CacheClusterId = aws_elasticache_cluster.main.cluster_id  # target this specific Redis cluster
  }

  alarm_description = "Redis CPU above 80%"  # human-readable description shown in the AWS console
}
